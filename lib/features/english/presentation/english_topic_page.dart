import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/illustrations.dart';
import '../../../core/common/widgets/edge_swipe_back.dart';
import '../../../core/motion/motion.dart';
import '../../../core/time/clock.dart';
import '../application/english_rewards.dart';
import '../application/english_sessions.dart';
import '../data/practice_session_repository_provider.dart';
import '../data/topic_catalog.dart';
import '../domain/practice_session.dart';
import '../domain/practice_session_repository.dart';
import '../domain/practice_topic.dart';
import '../domain/rewards.dart';
import '../domain/restitution_format.dart';
import '../english_routes.dart';
import 'session_chrome.dart';
import 'session_navigation.dart';

/// Step 1 of a session: the topic and format drawn at random, the research
/// timer, and notes taken without AI, saved as they are written.
class EnglishTopicPage extends StatelessWidget {
  const EnglishTopicPage({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return SessionLoader(
      sessionId: sessionId,
      builder: (context, session) => _Research(
        // A new topic starts afresh: notes and timer included.
        key: ValueKey('${session.id}/${session.topicId}'),
        session: session,
      ),
    );
  }
}

class _Research extends ConsumerStatefulWidget {
  const _Research({super.key, required this.session});

  final PracticeSession session;

  @override
  ConsumerState<_Research> createState() => _ResearchState();
}

class _ResearchState extends ConsumerState<_Research> {
  /// How long typing must pause before the notes are saved.
  static const _saveDelay = Duration(milliseconds: 800);

  late final _notes = TextEditingController(text: widget.session.notes);

  /// Read once, so a save can still be made while the page closes.
  late final PracticeSessionRepository _repository;
  Timer? _pendingSave;
  Timer? _ticker;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _repository = ref.read(practiceSessionRepositoryProvider);
    // The timer is redrawn every second from the session's start, so it is
    // right however long the page was away.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    // Notes typed just before leaving are not lost.
    if (_pendingSave?.isActive ?? false) {
      _pendingSave!.cancel();
      unawaited(_save());
    }
    _notes.dispose();
    super.dispose();
  }

  void _notesChanged(String _) {
    _pendingSave?.cancel();
    _pendingSave = Timer(_saveDelay, () => unawaited(_save()));
  }

  Future<void> _save() async {
    final text = _notes.text;
    try {
      await _repository.saveNotes(widget.session.id, text);
    } on Object {
      if (mounted) _say('Your notes could not be saved.');
    }
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Object {
      if (mounted) _say(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _anotherTopic() => _run(() {
    Haptics.light();
    return ref.read(practiceSessionActionsProvider).reroll(widget.session);
  }, 'Another topic could not be drawn.');

  /// Another roll after the free one, for gems.
  Future<void> _anotherTopicPaid() => _run(() async {
    final paid = await ref.read(rewardActionsProvider).spend(GemPrices.reroll);
    if (!paid) {
      _say('You need ${GemPrices.reroll} gems for another roll.');
      return;
    }
    Haptics.light();
    try {
      await ref
          .read(practiceSessionActionsProvider)
          .reroll(widget.session, paid: true);
    } on Object {
      // Nothing drawn: the gems come back.
      await ref.read(rewardActionsProvider).earn(GemPrices.reroll);
      rethrow;
    }
  }, 'Another topic could not be drawn.');

  Future<void> _doneResearching() => _run(() async {
    _pendingSave?.cancel();
    await _repository.saveNotes(widget.session.id, _notes.text);
    final session = await _repository.startPresenting(widget.session.id);
    if (mounted) openSession(context, session);
  }, 'The session could not move on.');

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final topic = topicById(session.topicId);
    final sinceStart = ref
        .read(clockProvider)()
        .toUtc()
        .difference(session.startedAt);
    final elapsed = sinceStart.isNegative ? Duration.zero : sinceStart;
    void leave() => context.goNamed(englishRouteName);

    final gems = ref.watch(gemsProvider);

    return EdgeSwipeBack(
      onBack: leave,
      child: Scaffold(
        // The reveal, on the icon's turquoise with a few bright bits.
        backgroundColor: AppColors.highlight,
        body: Stack(
          children: [
            const Positioned.fill(child: _RevealBackdrop()),
            SafeArea(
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
                                    icon: Icons.chevron_left_rounded,
                                    label: 'Back to Today',
                                    onTap: leave,
                                  ),
                                  const Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Illustration(
                                          challengeDie,
                                          width: 28,
                                          height: 28,
                                        ),
                                        SizedBox(width: AppSpacing.sm),
                                        Flexible(
                                          child: Text(
                                          'The dice picked…',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 44),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.lg + 2),
                              // Flips in on arrival, and again for another topic.
                              FlipIn(
                                key: ValueKey('flip-${topic.id}'),
                                child: _TopicCard(
                                  title: topic.title,
                                  prompt: topic.prompt,
                                  categories: topic.categories,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg + 2),
                              RiseIn(
                                key: ValueKey('format-${topic.id}'),
                                delay: const Duration(milliseconds: 450),
                                child: _FormatRow(format: session.format),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              // Another roll: free once, then for gems.
                              if (session.canReroll)
                                _RerollButton(
                                  buttonKey: const ValueKey('another-topic'),
                                  label: 'Re-roll · 1 free',
                                  onTap: _busy ? null : _anotherTopic,
                                )
                              else if (session.canRerollPaid)
                                _RerollButton(
                                  buttonKey: const ValueKey(
                                    'another-topic-paid',
                                  ),
                                  label: 'Re-roll · ${GemPrices.reroll} gems',
                                  onTap: _busy || gems < GemPrices.reroll
                                      ? null
                                      : _anotherTopicPaid,
                                ),
                              const SizedBox(height: AppSpacing.lg + 2),
                              _NotesCard(
                                controller: _notes,
                                onChanged: _notesChanged,
                              ),
                              const SizedBox(height: AppSpacing.lg + 2),
                              Container(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  14,
                                  16,
                                  14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: AppShadows.card,
                                ),
                                child: _ResearchTimer(elapsed: elapsed),
                              ),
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
                          buttonKey: const ValueKey('done-researching'),
                          label: "I'm ready, let's explain",
                          icon: Icons.arrow_forward_rounded,
                          onTap: _busy ? null : _doneResearching,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The turquoise behind the reveal: two lighter discs and a few bright
/// bits, as in the redesign.
class _RevealBackdrop extends StatelessWidget {
  const _RevealBackdrop();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: FittedBox(
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      child: Illustration(
        '<svg viewBox="0 0 390 844">'
        '<circle cx="360" cy="120" r="130" fill="#74CEDA"/>'
        '<circle cx="20" cy="760" r="160" fill="#74CEDA"/>'
        '<rect x="34" y="190" width="10" height="10" rx="2" fill="#FFC857" transform="rotate(20 39 195)"/>'
        '<rect x="352" y="250" width="8" height="14" rx="2" fill="#F07A4A"/>'
        '<circle cx="30" cy="480" r="5" fill="#FFFFFF"/>'
        '<rect x="356" y="520" width="10" height="10" rx="2" fill="#FFFFFF"/>'
        '<circle cx="348" cy="420" r="4" fill="#FFC857"/></svg>',
        width: 390,
        height: 844,
      ),
    ),
  );
}

/// Another roll of the topic: an outlined pill.
class _RerollButton extends StatelessWidget {
  const _RerollButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: buttonKey,
    onPressed: onTap,
    icon: const Icon(Icons.casino_outlined, size: 18),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: AppColors.ink,
      side: const BorderSide(color: AppColors.ink, width: 2),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    ),
  );
}

/// The topic drawn, as the redesign reveals it: a white card on a
/// turquoise step, the drawing of its world on top, then its themes, title
/// and what to find out.
class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.title,
    required this.prompt,
    required this.categories,
  });

  final String title;
  final String prompt;
  final List<String> categories;

  static const _chips = [
    (AppColors.primarySoft, AppColors.primary),
    (AppColors.accentSoft, AppColors.accentStrong),
    (AppColors.coralSoft, AppColors.coralStrong),
  ];

  @override
  Widget build(BuildContext context) {
    final world = TopicWorld.of(
      categories.isEmpty ? '' : categoryName(categories.first),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Color(0xFF2A9DAD), offset: Offset(0, 14)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its world: a sun, two hills, and the world's drawing.
          Container(
            height: 170,
            color: world.background,
            child: Stack(
              children: [
                const Positioned(
                  right: 44,
                  top: 22,
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0xFFFFC857),
                  ),
                ),
                const Positioned.fill(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomCenter,
                    child: Illustration(
                      '<svg viewBox="0 0 342 170">'
                      '<path d="M0 120c60-20 120-24 180-10s110 16 162-4v64H0z" fill="#FFFFFF" opacity=".55"/>'
                      '<path d="M0 142c80-16 160-14 240 0s70 8 102 2v26H0z" fill="#FFFFFF" opacity=".8"/></svg>',
                      width: 342,
                      height: 170,
                    ),
                  ),
                ),
                Center(
                  child: Illustration(
                    world.svg,
                    width: 96,
                    height: 96,
                    semanticLabel: world.label,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (index, category) in categories.indexed)
                      _Chip(
                        label: categoryName(category),
                        colors: _chips[index % _chips.length],
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  title,
                  key: const ValueKey('topic-title'),
                  style: const TextStyle(
                    fontFamily: displayFontFamily,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.08,
                    letterSpacing: -0.3,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  prompt,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm + 2),
                Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${researchTime.inMinutes} min research · then explain it',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A category without its emoji: "🏛️ History" is shown as "History".
String categoryName(String category) => themeName(category);

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.colors});

  final String label;

  /// Its background, and its text.
  final (Color, Color) colors;

  @override
  Widget build(BuildContext context) => Container(
    height: 26,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: colors.$1,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: colors.$2,
      ),
    ),
  );
}

/// The format the dice chose, on a dark pill: "The dice says you'll" and
/// what, spoken or written, and how long.
class _FormatRow extends StatelessWidget {
  const _FormatRow({required this.format});

  final RestitutionFormat format;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
    decoration: BoxDecoration(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(28),
      boxShadow: AppShadows.lifted,
    ),
    child: Row(
      children: [
        // Both shrink on narrow screens and large text, rather than
        // pushing the row off the edge.
        Flexible(
          flex: 2,
          child: Text(
            "The dice says you'll",
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.surface,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(
                  format.spoken ? Icons.mic_none_rounded : Icons.edit_outlined,
                  size: 18,
                  color: AppColors.ink,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    format.summary,
                    key: const ValueKey('topic-format'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The notes, taken without AI and saved as they are written.
class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadows.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_outlined, size: 18, color: AppColors.ink),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'My notes',
                  style: textTheme.titleMedium?.copyWith(fontSize: 15),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'AI-free',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 2),
          TextField(
            key: const ValueKey('research-notes'),
            controller: controller,
            onChanged: onChanged,
            minLines: 5,
            maxLines: 12,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.text,
            ),
            decoration: InputDecoration(
              hintText: 'Write down what you find, in English.',
              filled: true,
              fillColor: AppColors.background,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Research away from the app, then come back. Your notes are '
            'saved as you write.',
            style: textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// How long the research has taken, out of the time it is given.
class _ResearchTimer extends StatelessWidget {
  const _ResearchTimer({required this.elapsed});

  /// Time since the research started.
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final over = elapsed >= researchTime;
    final shown = over ? researchTime : elapsed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      over ? "Time's up: present when ready" : 'Research time',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Text.rich(
                  key: const ValueKey('research-time'),
                  TextSpan(
                    text: clock(shown),
                    children: [
                      TextSpan(
                        text: ' / ${clock(researchTime)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFamily: displayFontFamily,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              value: shown.inSeconds / researchTime.inSeconds,
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              color: over ? AppColors.accent : AppColors.highlight,
              backgroundColor: AppColors.surfaceMuted,
              semanticsLabel: 'Research time used',
            ),
          ),
        ],
      ),
    );
  }
}

/// A duration as minutes and seconds, "12:40".
String clock(Duration duration) {
  final minutes = duration.inMinutes.toString().padLeft(2, '0');
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
