import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/ai/backend_client.dart';
import '../../../core/auth/auth_actions.dart';
import '../../../core/auth/session.dart';
import '../../../core/audio/transcriber.dart';
import '../../../core/common/widgets/edge_swipe_back.dart';
import '../../../core/common/widgets/load_failure.dart';
import '../../../core/motion/lee.dart';
import '../../../core/motion/motion.dart';
import '../application/english_feedback.dart';
import '../application/english_recordings.dart';
import '../application/english_rewards.dart';
import '../application/english_transcriptions.dart';
import '../data/topic_catalog.dart';
import '../domain/badges.dart';
import '../domain/kept_words.dart';
import '../domain/practice_session.dart';
import '../domain/session_feedback.dart';
import '../english_routes.dart';
import 'session_chrome.dart';
import 'session_navigation.dart';
import 'reward_screen.dart';
import 'voice_recorder_panel.dart';
import 'word_sort.dart';

/// Step 3 of a session: the correction of what was written.
///
/// The first time a written presentation is shown here, its correction is
/// asked for and kept; afterwards it is shown from the device. A spoken
/// presentation keeps no text, so there is nothing to correct yet.
class EnglishFeedbackPage extends StatelessWidget {
  const EnglishFeedbackPage({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return SessionLoader(
      sessionId: sessionId,
      builder: (context, session) => session.isCompleted
          ? _FeedbackForSession(key: ValueKey(session.id), session: session)
          : _NotSentYet(session: session),
    );
  }
}

class _NotSentYet extends StatelessWidget {
  const _NotSentYet({required this.session});

  final PracticeSession session;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'This presentation has not been sent yet.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () => openSession(context, session),
                  child: const Text('Continue the session'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackForSession extends ConsumerStatefulWidget {
  const _FeedbackForSession({super.key, required this.session});

  final PracticeSession session;

  @override
  ConsumerState<_FeedbackForSession> createState() =>
      _FeedbackForSessionState();
}

class _FeedbackForSessionState extends ConsumerState<_FeedbackForSession> {
  var _requesting = false;

  /// The correction just arrived on this page: it is revealed, not shown.
  var _justReceived = false;
  BackendFailure? _failure;

  /// Asked for once by itself; after that, only when the person retries.
  var _askedOnce = false;

  var _transcribing = false;
  TranscriptionFailure? _transcriptionFailure;

  /// Like the correction: transcribed once by itself, then on retry.
  var _transcribedOnce = false;

  Future<void> _transcribe() async {
    if (_transcribing) return;
    setState(() {
      _transcribing = true;
      _transcriptionFailure = null;
    });
    try {
      await ref
          .read(transcriptionActionsProvider)
          .transcribe(widget.session.id);
    } on TranscriptionException catch (e) {
      debugPrint('Transcription failed: $e');
      if (mounted) setState(() => _transcriptionFailure = e.failure);
    } on Object catch (e) {
      debugPrint('Transcription failed: $e');
      if (mounted) {
        setState(() => _transcriptionFailure = TranscriptionFailure.failed);
      }
    } finally {
      if (mounted) setState(() => _transcribing = false);
    }
  }

  /// Runs [action] once, after this frame.
  void _soon(Future<void> Function() action) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) action();
      });

  Future<void> _request() async {
    if (_requesting) return;
    setState(() {
      _requesting = true;
      _failure = null;
    });
    try {
      final feedback = await ref
          .read(feedbackActionsProvider)
          .requestFor(widget.session);
      if (mounted) {
        Haptics.success();
        setState(() => _justReceived = true);
        if (ref.read(showRewardsProvider)) unawaited(_reward(feedback));
      }
    } on BackendException catch (e) {
      debugPrint('Feedback request failed: $e');
      if (mounted) setState(() => _failure = e.failure);
    } on Object catch (e) {
      debugPrint('Feedback request failed: $e');
      if (mounted) setState(() => _failure = BackendFailure.unexpected);
    } finally {
      // One correction more, or none: either way the quota shown changes.
      if (mounted) {
        ref.invalidate(quotaProvider);
        setState(() => _requesting = false);
      }
    }
  }

  /// The gems, streak, words and badge a correction just gave, shown over
  /// it, once per session.
  Future<void> _reward(SessionFeedback feedback) async {
    final session = widget.session;
    try {
      final known = ref.read(feedbacksProvider).value ?? const {};
      final earned = [...?ref.read(badgesEarnedProvider)];
      // The correction just stored may not be counted yet.
      if (!known.containsKey(session.id) &&
          !earned.contains(LeeraBadge.firstSteps)) {
        earned.insert(0, LeeraBadge.firstSteps);
      }
      final reward = await ref
          .read(rewardActionsProvider)
          .rewardCorrection(
            sessionId: session.id,
            average: feedback.scores.average,
            earned: earned,
          );
      if (reward == null || !mounted) return;
      await showRewardScreen(
        context,
        score: feedback.scores.average,
        topic: topicById(session.topicId).title,
        gems: reward.gems,
        streak: ref.read(streakProvider) ?? 0,
        newWords: wordsOf(session.id, feedback).length,
        badge: reward.badges.firstOrNull,
      );
    } on Object catch (e) {
      debugPrint('The reward could not be shown: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final feedbacks = ref.watch(feedbacksProvider);
    final recordings = ref.watch(recordingsProvider);
    final recording = recordings.value?[session.id];
    final transcript = recording?.transcript;
    final player = switch (recording) {
      final recording? => RecordingPlayer(recording: recording),
      null => null,
    };

    final Widget body = switch (feedbacks) {
      AsyncError() => LoadFailure(
        message: 'Your corrections could not be loaded.',
        onRetry: () => ref.invalidate(feedbacksProvider),
      ),
      AsyncData(value: final stored) when stored[session.id] != null =>
        _Correction(
          session: session,
          feedback: stored[session.id]!,
          reveal: _justReceived,
        ),
      // Spoken: the recording must be there, then heard, before anything
      // can be corrected.
      _ when session.presentation == null && !recordings.hasValue =>
        const SizedBox.shrink(),
      _ when session.presentation == null && recording == null =>
        const _Message(
          key: ValueKey('spoken-not-corrected'),
          title: 'Nothing was recorded',
          text:
              'This presentation was sent without a recording, so there is '
              'nothing to correct. Record or write your next one to get a '
              'correction.',
        ),
      _
          when session.presentation == null &&
              transcript == null &&
              _transcriptionFailure != null =>
        _Message(
          key: const ValueKey('transcription-failed'),
          title: 'Your recording is safe, but not yet in words',
          text: describeTranscriptionFailure(_transcriptionFailure!),
          action: FilledButton(
            key: const ValueKey('retry-transcription'),
            onPressed: _transcribe,
            child: const Text('Try again'),
          ),
        ),
      _ when session.presentation == null && transcript == null => () {
        if (!_transcribedOnce) {
          _transcribedOnce = true;
          _soon(_transcribe);
        }
        return const _Waiting(
          key: ValueKey('transcribing'),
          title: 'Listening to your recording…',
          text:
              'It is turned into text on this device whenever it can be, '
              'then corrected like a written one.',
          steps: _spokenSteps,
          current: 0,
        );
      }(),
      _ when session.presentation == null && transcript!.trim().isEmpty =>
        _Message(
          key: const ValueKey('nothing-heard'),
          title: 'Nothing could be heard',
          text:
              'No words were found in this recording, so there is nothing to '
              'correct. Check that the microphone is not covered next time.',
          action: FilledButton(
            key: const ValueKey('retry-transcription'),
            onPressed: _transcribe,
            child: const Text('Listen again'),
          ),
        ),
      AsyncData() when _failure != null => _Message(
        key: const ValueKey('feedback-failed'),
        title: 'No correction this time',
        text: describeBackendFailure(_failure!),
        action: Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            if (_failure != BackendFailure.quotaExceeded)
              FilledButton(
                key: const ValueKey('retry-feedback'),
                onPressed: _request,
                child: const Text('Try again'),
              ),
            if (_failure == BackendFailure.quotaExceeded)
              FilledButton(
                key: const ValueKey('feedback-open-plus'),
                onPressed: () => context.pushNamed(plusRouteName),
                child: const Text('Get Leera Plus'),
              ),
            if (_failure == BackendFailure.quotaExceeded)
              OutlinedButton(
                key: const ValueKey('feedback-open-account'),
                onPressed: () => context.pushNamed(accountRouteName),
                child: const Text('See my account'),
              ),
          ],
        ),
      ),
      AsyncData() => () {
        if (!_askedOnce) {
          _askedOnce = true;
          _soon(_request);
        }
        return _Waiting(
          key: const ValueKey('feedback-loading'),
          title: 'Claude is reading your presentation…',
          text:
              'This takes a few seconds. Stay here, or come back later: '
              'your presentation is saved.',
          steps: session.presentation == null ? _spokenSteps : _writtenSteps,
          current: session.presentation == null ? 1 : 0,
        );
      }(),
      _ => const SizedBox.shrink(),
    };

    void close() => context.goNamed(englishRouteName);

    final celebrate = body is _Correction && body.celebrates;
    return EdgeSwipeBack(
      onBack: close,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.xl,
                              AppSpacing.md,
                              AppSpacing.xl,
                              AppSpacing.xl,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    RoundIconButton(
                                      key: const ValueKey('session-leave'),
                                      icon: Icons.close_rounded,
                                      label: 'Close',
                                      onTap: close,
                                    ),
                                    const Expanded(child: StepDots(current: 2)),
                                    const SizedBox(width: 44),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                if (body is _Correction) ...[
                                  body.header(context),
                                  const SizedBox(height: AppSpacing.lg),
                                  body,
                                ] else ...[
                                  const StepEyebrow(
                                    icon: Icons.auto_awesome_rounded,
                                    label: 'Step 3 · Feedback',
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  body,
                                ],
                                if (session.presentation
                                    case final presentation?) ...[
                                  const SizedBox(height: AppSpacing.lg + 4),
                                  _WhatYouWrote(presentation),
                                ] else if (player != null) ...[
                                  const SizedBox(height: AppSpacing.lg + 4),
                                  _WhatYouSaid(
                                    player: player,
                                    transcript: transcript,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.sm,
                            AppSpacing.xl,
                            AppSpacing.lg,
                          ),
                          child: BottomActionButton(
                            buttonKey: const ValueKey('feedback-done'),
                            // While Claude works, leaving is "later", not "done".
                            label: body is _Waiting
                                ? 'Come back later'
                                : 'Done',
                            icon: body is _Waiting
                                ? Icons.schedule_rounded
                                : Icons.check_rounded,
                            onTap: close,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Earned: a mean of 7 or more, on a correction just received.
            if (celebrate)
              const Positioned.fill(
                child: ConfettiBurst(key: ValueKey('confetti')),
              ),
          ],
        ),
      ),
    );
  }
}

/// A white card with the design's radius.
class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg + 4),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: AppShadows.card,
      borderRadius: BorderRadius.circular(22),
    ),
    child: child,
  );
}

/// A section title with its icon: "To fix", "Words to keep".
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppColors.ink),
      const SizedBox(width: AppSpacing.sm),
      Text(
        title,
        style: const TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
        ),
      ),
    ],
  );
}

const _spokenSteps = [
  'Hearing your voice',
  'Reading what you said',
  'Writing your correction',
];
const _writtenSteps = ['Reading what you wrote', 'Writing your correction'];

/// Waiting for the transcription or the correction: Lee thinking on the
/// dusk stage of Today, and where the work has got to.
class _Waiting extends StatelessWidget {
  const _Waiting({
    super.key,
    required this.title,
    required this.text,
    required this.steps,
    required this.current,
  });

  final String title;
  final String text;
  final List<String> steps;

  /// The step under way; those before it are done.
  final int current;

  static const _dusk = Color(0xFF17505A);
  static const _muted = Color(0xFFB9D6DA);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
    decoration: BoxDecoration(
      color: _dusk,
      borderRadius: BorderRadius.circular(28),
      boxShadow: AppShadows.lifted,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _ThinkingLee(),
        const SizedBox(height: AppSpacing.lg),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: displayFontFamily,
            fontSize: 22,
            height: 1.15,
            fontWeight: FontWeight.w800,
            color: AppColors.surface,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.4, color: _muted),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final (index, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: _WaitStep(
              label: step,
              done: index < current,
              active: index == current,
            ),
          ),
      ],
    ),
  );
}

/// One line of the work: done, under way, or to come.
class _WaitStep extends StatelessWidget {
  const _WaitStep({
    required this.label,
    required this.done,
    required this.active,
  });

  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    height: 46,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: active ? const Color(0xFF1F6470) : const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(23),
    ),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 22,
          child: done
              ? const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.highlight,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: AppColors.ink,
                  ),
                )
              : active
              ? const _Dots()
              : Center(
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0x40FFFFFF),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active || done
                  ? AppColors.surface
                  : AppColors.surface.withValues(alpha: 0.5),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Three peach dots taking turns: still working.
class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 1),
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(
                alpha: ((_controller.value * 3).floor() % 3) == i ? 1 : 0.35,
              ),
              shape: BoxShape.circle,
            ),
          ),
      ],
    ),
  );
}

/// Leera's loading sign: Lee thinking in a soft glow, its sprout swaying.
class _ThinkingLee extends StatelessWidget {
  const _ThinkingLee();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      key: const ValueKey('thinking-lee'),
      width: 148,
      height: 148,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF1F6470),
        shape: BoxShape.circle,
      ),
      child: const Lee(
        size: 112,
        mood: LeeMood.thinking,
        color: Color(0xFFFCF6F1),
        semanticLabel: 'Claude is correcting',
      ),
    ),
  );
}

/// A short message card, with an optional action under it.
class _Message extends StatelessWidget {
  const _Message({
    super.key,
    required this.title,
    required this.text,
    this.action,
  });

  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(text, style: textTheme.bodyMedium),
          if (action case final action?) ...[
            const SizedBox(height: AppSpacing.lg),
            action,
          ],
        ],
      ),
    );
  }
}

class _WhatYouWrote extends StatelessWidget {
  const _WhatYouWrote(this.presentation);

  final String presentation;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What you wrote', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          Text(
            presentation,
            key: const ValueKey('sent-presentation'),
            style: textTheme.bodyLarge?.copyWith(
              color: AppColors.text,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

/// A spoken presentation: the recording, and the text heard in it once it
/// has been transcribed.
class _WhatYouSaid extends StatelessWidget {
  const _WhatYouSaid({required this.player, required this.transcript});

  final Widget player;
  final String? transcript;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What you said', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          player,
          if (transcript case final transcript? when transcript.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              transcript,
              key: const ValueKey('sent-transcript'),
              style: textTheme.bodyLarge?.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Transcribed automatically: punctuation and spelling come from '
              'the transcription, not from you.',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// A correction received: the headline and level, then the scores, what to
/// fix, the words to keep and where to go further.
class _Correction extends StatelessWidget {
  const _Correction({
    required this.session,
    required this.feedback,
    this.reveal = false,
  });

  final PracticeSession session;
  final SessionFeedback feedback;

  /// Just arrived: the level climbs, the scores fill, the rest rises after,
  /// with confetti for a mean of 7 or more. Shown as it is otherwise.
  final bool reveal;

  /// When the sections below the scores rise, once the bars are full.
  static const _restDelay = Duration(milliseconds: 1300);

  /// Whether this correction earns confetti.
  bool get celebrates => reveal && feedback.scores.average >= 7;

  Widget _riseIfRevealed(Widget child) =>
      reveal ? RiseIn(delay: _restDelay, child: child) : child;

  /// The step, the headline and the estimated level, at the top of the page.
  Widget header(BuildContext context) => Row(
    key: const ValueKey('feedback-summary'),
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StepEyebrow(
              icon: Icons.auto_awesome_rounded,
              label: 'Step 3 · Feedback',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              withoutEmoji(feedback.headline),
              key: const ValueKey('feedback-headline'),
              style: const TextStyle(
                fontFamily: displayFontFamily,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                height: 1.05,
                letterSpacing: -0.6,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      _LevelBox(level: feedback.estimatedLevel, reveal: reveal),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scores = feedback.scores;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          feedback.summary,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.text),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Card(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            children: [
              for (final (index, (icon, label, score)) in [
                (Icons.text_fields_rounded, 'Grammar', scores.grammar),
                (Icons.menu_book_outlined, 'Vocabulary', scores.vocabulary),
                (Icons.waves_rounded, 'Naturalness', scores.naturalness),
                (Icons.layers_outlined, 'Structure', scores.structure),
                (Icons.lightbulb_outline_rounded, 'Content', scores.content),
              ].indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.md),
                _ScoreRow(
                  icon: icon,
                  label: label,
                  score: score,
                  // One after the other, once the level has landed.
                  delay: reveal
                      ? Duration(milliseconds: 450 + index * 110)
                      : null,
                ),
              ],
            ],
          ),
        ),
        // The rest rises once the scores are in.
        _riseIfRevealed(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xl - 4),
              const _SectionTitle(icon: Icons.edit_outlined, title: 'To fix'),
              if (feedback.corrections.isEmpty) ...[
                const SizedBox(height: AppSpacing.sm + 2),
                Text(
                  // A short take with low scores has nothing to fix, but nothing
                  // to praise either.
                  feedback.scores.average >= 5
                      ? 'Nothing to fix this time. Well done!'
                      : 'No mistakes to point out this time.',
                  key: const ValueKey('no-corrections'),
                  style: textTheme.bodyMedium,
                ),
              ],
              for (final correction in feedback.corrections) ...[
                const SizedBox(height: AppSpacing.sm + 2),
                _CorrectionCard(correction),
              ],
              if (feedback.recurringMistakesSeen.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  key: const ValueKey('recurring-seen'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.replay_rounded,
                      size: 16,
                      color: AppColors.coralStrong,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Back again: ${feedback.recurringMistakesSeen.join(', ')}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.coralStrong,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (feedback.vocabulary.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl - 4),
                const _SectionTitle(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Words to keep',
                ),
                const SizedBox(height: AppSpacing.sm + 2),
                for (final item in feedback.vocabulary) ...[
                  VocabularyCard(item),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
              if (feedback.followUpQuestions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl - 4),
                const _SectionTitle(
                  icon: Icons.explore_outlined,
                  title: 'To go further',
                ),
                for (final question in feedback.followUpQuestions) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    question,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.text,
                    ),
                  ),
                ],
              ],
              // Last: what to review, from this correction.
              if (wordsOf(session.id, feedback) case final words
                  when words.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl - 4),
                const _SectionTitle(
                  icon: Icons.style_outlined,
                  title: 'Your review cards',
                ),
                const SizedBox(height: AppSpacing.sm),
                ReviewCardsToSort(words: words),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One score out of 10: teal from 7, coral below.
class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.icon,
    required this.label,
    required this.score,
    this.delay,
  });

  final IconData icon;
  final String label;
  final int score;

  /// When revealed: the bar fills and the number counts up after this.
  final Duration? delay;

  static const _fill = Duration(milliseconds: 900);

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.text,
    );
    final color = score >= 7 ? AppColors.highlight : AppColors.coral;
    final delay = motionOn(context) ? this.delay : null;

    Widget bar(double value) => ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 8,
        color: color,
        backgroundColor: AppColors.surfaceMuted,
      ),
    );

    final scoreStyle = text.copyWith(fontWeight: FontWeight.w800);
    return Semantics(
      label: '$label: $score out of 10',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 10),
          SizedBox(width: 100, child: Text(label, style: text)),
          Expanded(
            child: delay == null
                ? bar(score / 10)
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: score / 10),
                    duration: delay + _fill,
                    curve: Interval(
                      delay.inMilliseconds / (delay + _fill).inMilliseconds,
                      1,
                      curve: Curves.easeOutCubic,
                    ),
                    builder: (context, value, _) => bar(value),
                  ),
          ),
          SizedBox(
            width: 28,
            child: Align(
              alignment: Alignment.centerRight,
              child: delay == null
                  ? Text('$score', style: scoreStyle)
                  : CountUp(
                      value: score,
                      delay: delay,
                      duration: _fill,
                      style: scoreStyle,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelBox extends StatefulWidget {
  const _LevelBox({required this.level, this.reveal = false});

  final String level;

  /// Climbs the levels below it before landing on it, with a pop.
  final bool reveal;

  @override
  State<_LevelBox> createState() => _LevelBoxState();
}

class _LevelBoxState extends State<_LevelBox> {
  /// The level shown while climbing; null once landed.
  String? _climbing;
  Timer? _timer;
  var _landed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final target = cefrLevels.indexOf(widget.level);
    if (_timer != null || _landed || !widget.reveal || target <= 0) return;
    if (!motionOn(context)) return;
    // From the first level, at most four steps, up to the one estimated.
    final from = math.max(0, target - 4);
    var step = from;
    _climbing = cefrLevels[step];
    _timer = Timer.periodic(const Duration(milliseconds: 160), (timer) {
      step++;
      if (!mounted) return timer.cancel();
      setState(() {
        if (step >= target) {
          timer.cancel();
          _climbing = null;
          _landed = true;
        } else {
          _climbing = cefrLevels[step];
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SelectPop(
      selected: _landed,
      child: Container(
        key: const ValueKey('estimated-level'),
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color: AppColors.highlight,
          borderRadius: BorderRadius.circular(22),
        ),
        padding: const EdgeInsets.all(6),
        // Scaled down rather than cut off, for a long level or large text.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _climbing ?? widget.level,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: displayFontFamily,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: AppColors.ink,
                ),
              ),
              const Text(
                'estimated',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard(this.correction);

  final Correction correction;

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      height: 1.45,
      color: AppColors.textMuted,
    );

    Widget line(IconData icon, Color color, Widget text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: text),
      ],
    );

    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(
            Icons.close_rounded,
            AppColors.coralStrong,
            Text.rich(
              TextSpan(
                style: base,
                children: _highlighted(
                  correction.original,
                  correction.mistake,
                  const TextStyle(
                    decoration: TextDecoration.lineThrough,
                    decorationColor: AppColors.coral,
                    decorationThickness: 2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          line(
            Icons.check_rounded,
            AppColors.primary,
            Text.rich(
              TextSpan(
                style: base.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                ),
                children: _highlighted(
                  correction.corrected,
                  correction.fix,
                  const TextStyle(color: AppColors.primary),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          line(
            Icons.lightbulb_outline_rounded,
            AppColors.textMuted,
            Text(correction.explanation, style: base.copyWith(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// [text] with the first [part] of it in [style]; all plain if [part] is
/// empty or not in it.
List<TextSpan> _highlighted(String text, String part, TextStyle style) {
  final at = part.isEmpty ? -1 : text.indexOf(part);
  if (at < 0) return [TextSpan(text: text)];
  return [
    TextSpan(text: text.substring(0, at)),
    TextSpan(text: part, style: style),
    TextSpan(text: text.substring(at + part.length)),
  ];
}

/// An expression to keep, with its meaning and example.
class VocabularyCard extends StatelessWidget {
  const VocabularyCard(this.item, {super.key});

  final VocabularyItem item;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.expression,
            style: textTheme.titleMedium?.copyWith(
              fontSize: 15,
              color: AppColors.accentStrong,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.meaning,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.text),
          ),
          if (item.example.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '“${item.example}”',
              style: textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// The text without emoji: the design keeps headlines plain, and older
/// corrections still end with one ("Great explanation 🎤").
String withoutEmoji(String text) => text
    .replaceAll(
      RegExp(r'[\p{Extended_Pictographic}\u{FE0F}\u{200D}]', unicode: true),
      '',
    )
    .replaceAll(RegExp(r'\s{2,}'), ' ')
    .trim();
