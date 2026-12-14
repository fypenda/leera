import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/motion/lee.dart';
import '../../../core/motion/motion.dart';
import '../../../core/app_name.dart';
import '../../../core/audio/audio_playback.dart';
import '../../../core/audio/voice_recorder.dart';
import '../application/english_recordings.dart';
import '../domain/practice_session.dart';
import '../domain/session_recording.dart';

enum _Stage { ready, recording, paused, saving }

/// Recording a spoken presentation: start, pause, finish, listen, record
/// again. The take is kept with the session as soon as it is finished.
///
/// Nothing is recorded until the person taps the microphone, and the system
/// asks for the microphone the first time. Leaving the page mid-take throws
/// the take away; a kept recording stays until a new take replaces it.
class VoiceRecorderPanel extends ConsumerStatefulWidget {
  const VoiceRecorderPanel({
    super.key,
    required this.session,
    required this.onBusyChanged,
  });

  final PracticeSession session;

  /// Told when a take starts (true) and when it is kept or dropped (false),
  /// so the presentation is not sent mid-take.
  final ValueChanged<bool> onBusyChanged;

  @override
  ConsumerState<VoiceRecorderPanel> createState() => _VoiceRecorderPanelState();
}

class _VoiceRecorderPanelState extends ConsumerState<VoiceRecorderPanel> {
  /// How many bars the waveform shows.
  static const _bars = 48;

  var _stage = _Stage.ready;
  var _denied = false;
  var _failed = false;
  var _elapsed = Duration.zero;
  final _levels = <double>[];
  StreamSubscription<RecordingProgress>? _progress;
  RecordingTarget? _target;

  Duration get _targetTime => widget.session.format.targetSpeakingTime;

  /// A take stops by itself at twice its target, so a forgotten recording
  /// does not run on.
  Duration get _cap => _targetTime * 2;

  /// Kept from the last build: `ref` may not be used once disposed.
  late VoiceRecorder _recorder;

  void _setStage(_Stage stage) {
    final wasBusy = _stage != _Stage.ready;
    setState(() => _stage = stage);
    final busy = stage != _Stage.ready;
    if (busy != wasBusy) widget.onBusyChanged(busy);
  }

  Future<void> _start() async {
    setState(() {
      _denied = false;
      _failed = false;
    });
    try {
      if (!await _recorder.requestPermission()) {
        if (mounted) setState(() => _denied = true);
        return;
      }
      final target = await ref
          .read(recordingActionsProvider)
          .newTarget(widget.session.id);
      await _recorder.start(target.path);
      if (!mounted) return;
      _target = target;
      _levels.clear();
      _elapsed = Duration.zero;
      _progress = _recorder.progress.listen(_onProgress);
      Haptics.light();
      _setStage(_Stage.recording);
    } on Object catch (error) {
      debugPrint('Recording could not start: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onProgress(RecordingProgress progress) {
    if (!mounted || _stage != _Stage.recording) return;
    setState(() {
      _elapsed = progress.elapsed;
      _levels.add(displayLevel(progress.level));
      if (_levels.length > _bars) _levels.removeAt(0);
    });
    if (progress.elapsed >= _cap) unawaited(_finish());
  }

  Future<void> _pause() async {
    await _recorder.pause();
    if (mounted) _setStage(_Stage.paused);
  }

  Future<void> _resume() async {
    await _recorder.resume();
    if (mounted) _setStage(_Stage.recording);
  }

  Future<void> _finish() async {
    final target = _target;
    if (target == null || _stage == _Stage.saving) return;
    _setStage(_Stage.saving);
    Haptics.success();
    await _progress?.cancel();
    _progress = null;
    try {
      final duration = await _recorder.stop();
      await ref
          .read(recordingActionsProvider)
          .keep(
            widget.session.id,
            fileName: target.fileName,
            duration: duration < const Duration(seconds: 1)
                ? const Duration(seconds: 1)
                : duration,
          );
    } on Object catch (error) {
      debugPrint('The recording could not be kept: $error');
      if (mounted) setState(() => _failed = true);
    } finally {
      _target = null;
      if (mounted) _setStage(_Stage.ready);
    }
  }

  @override
  void dispose() {
    unawaited(_progress?.cancel());
    // Leaving mid-take: the take is not kept.
    if (_stage == _Stage.recording || _stage == _Stage.paused) {
      unawaited(_recorder.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the recorder for as long as this panel is on screen.
    _recorder = ref.watch(voiceRecorderProvider);
    final recording = ref
        .watch(recordingsProvider)
        .value?[widget.session.id];

    final Widget body = switch ((_stage, recording)) {
      (_Stage.ready, final recording?) => _Recorded(
        recording: recording,
        onRecordAgain: widget.session.isCompleted ? null : _start,
      ),
      (_Stage.ready, null) => _Ready(
        target: _targetTime,
        onStart: widget.session.isCompleted ? null : _start,
      ),
      _ => _Recording(
        elapsed: _elapsed,
        target: _targetTime,
        levels: _levels,
        paused: _stage == _Stage.paused,
        saving: _stage == _Stage.saving,
        onPause: _pause,
        onResume: _resume,
        onFinish: _finish,
      ),
    };

    // The redesign's stage: one dark card for every state of the take, so
    // starting, speaking and listening back feel like the same place.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: _stageColor,
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppShadows.lifted,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: body,
          ),
          if (_denied)
            _StageNote(
              key: const ValueKey('microphone-denied'),
              '$appName may not use the microphone. Allow it in the Settings '
              'app, under $appName › Microphone, or switch to writing ✍️.',
            ),
          if (_failed)
            const _StageNote(
              key: ValueKey('recording-failed'),
              'The recording did not work. Try again.',
            ),
        ],
      ),
    );
  }
}

/// The dark stage behind the recorder, and its raised parts.
const _stageColor = Color(0xFF1B2830);
const _stageRaised = Color(0xFF2A3A44);
const _stageMuted = Color(0xFFB7C4CA);

/// A short warning on the stage.
class _StageNote extends StatelessWidget {
  const _StageNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 14,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: Color(0xFFF7B49A),
      ),
    ),
  );
}

class _Ready extends StatelessWidget {
  const _Ready({required this.target, required this.onStart});

  final Duration target;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: AppSpacing.sm),
        // Lee waits, headphones on, for the first word.
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 150,
                height: 150,
                decoration: const BoxDecoration(
                  color: Color(0xFF24414B),
                  shape: BoxShape.circle,
                ),
              ),
              const Lee(
                size: 112,
                mood: LeeMood.listening,
                color: Color(0xFFFCF6F1),
                semanticLabel: null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text(
          'Ready when you are',
          style: TextStyle(
            fontFamily: displayFontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.surface,
          ),
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        Text(
          'Aim for about ${formatRecordingLength(target)}. Take a breath, '
          'then tap to start.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            height: 1.4,
            color: _stageMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _BigRoundButton(
          key: const ValueKey('start-recording'),
          label: 'Start recording',
          icon: Icons.mic_rounded,
          onTap: onStart,
        ),
      ],
    );
  }
}

class _Recording extends StatelessWidget {
  const _Recording({
    required this.elapsed,
    required this.target,
    required this.levels,
    required this.paused,
    required this.saving,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
  });

  final Duration elapsed;
  final Duration target;
  final List<double> levels;
  final bool paused;
  final bool saving;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final over = elapsed > target;
    final progress = math.min(1.0, elapsed.inMilliseconds / target.inMilliseconds);
    const shown = 22;

    // Lee listening in a ring that fills with the time, the voice as a
    // wave under it.
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _stageRaised,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: paused
                            ? const Color(0xFFB7C4CA)
                            : const Color(0xFFF07A4A),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      paused ? 'Paused' : 'Listening…',
                      key: const ValueKey('recording-status'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.surface,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Shrinks rather than overflows on the narrowest phones.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text.rich(
                    key: const ValueKey('recording-time'),
                    TextSpan(
                      text: formatRecordingLength(elapsed),
                      style: const TextStyle(
                        fontFamily: displayFontFamily,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.surface,
                      ),
                      children: [
                        TextSpan(
                          text: ' / ${formatRecordingLength(target)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB7C4CA),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Lee, listening in its ring: its mouth and sprout follow the
          // voice, the ring fills with the time.
          SizedBox(
            key: const ValueKey('recording-lee'),
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!paused) const _Pulses(),
                SizedBox.square(
                  dimension: 200,
                  child: CustomPaint(
                    painter: _TimeRing(
                      progress: progress,
                      color: over ? AppColors.highlight : AppColors.accent,
                    ),
                  ),
                ),
                Lee(
                  size: 128,
                  mood: paused ? LeeMood.happy : LeeMood.listening,
                  level: paused
                      ? null
                      : _levelAt(_VoiceRecorderPanelState._bars - 1),
                  color: const Color(0xFFFCF6F1),
                  semanticLabel: null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // The voice, the latest on the right.
          ExcludeSemantics(
            child: SizedBox(
              height: 48,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < shown; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 6,
                      height:
                          8 +
                          40 *
                              (paused
                                  ? 0
                                  : _levelAt(
                                      _VoiceRecorderPanelState._bars - shown + i,
                                    )),
                      decoration: BoxDecoration(
                        color: i % 5 == 2 ? AppColors.accent : AppColors.highlight,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (over) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Time is up: wrap up when you are ready.',
              key: ValueKey('recording-over-time'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFFB7C4CA)),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              if (paused)
                _StageRound(
                  key: const ValueKey('resume-recording'),
                  label: 'Resume',
                  icon: Icons.mic_rounded,
                  onTap: saving ? null : onResume,
                )
              else
                _StageRound(
                  key: const ValueKey('pause-recording'),
                  label: 'Pause',
                  icon: Icons.pause_rounded,
                  onTap: saving ? null : onPause,
                ),
              const SizedBox(width: 14),
              Expanded(
                child: SizedBox(
                  height: 60,
                  child: FilledButton(
                    key: const ValueKey('finish-recording'),
                    onPressed: saving ? null : onFinish,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.ink,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text("I'm done"),
                  ),
                ),
              ),
            ],
          ),
        ],
    );
  }

  /// The level of the bar at [index], the latest on the right; 0 before
  /// anything was heard.
  double _levelAt(int index) {
    final offset = _VoiceRecorderPanelState._bars - levels.length;
    return index < offset ? 0 : levels[index - offset];
  }
}

class _Recorded extends StatelessWidget {
  const _Recorded({required this.recording, required this.onRecordAgain});

  final SessionRecording recording;
  final VoidCallback? onRecordAgain;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFF24414B),
                shape: BoxShape.circle,
              ),
              child: const Lee(
                size: 62,
                mood: LeeMood.celebrating,
                color: Color(0xFFFCF6F1),
                semanticLabel: null,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your recording',
                    style: TextStyle(
                      fontFamily: displayFontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    onRecordAgain == null
                        ? 'Listen back to it.'
                        : 'Listen back, then send it, or record a new take.',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: _stageMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        RecordingPlayer(recording: recording, dark: true),
        if (onRecordAgain case final recordAgain?) ...[
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              key: const ValueKey('record-again'),
              onPressed: recordAgain,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('Record again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.surface,
                side: const BorderSide(color: Color(0xFF3E525D), width: 1.5),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Listening to a kept recording: play or pause, and how far along it is.
class RecordingPlayer extends ConsumerStatefulWidget {
  const RecordingPlayer({
    super.key,
    required this.recording,
    this.dark = false,
  });

  final SessionRecording recording;

  /// On the recorder's dark stage rather than a white card.
  final bool dark;

  @override
  ConsumerState<RecordingPlayer> createState() => _RecordingPlayerState();
}

class _RecordingPlayerState extends ConsumerState<RecordingPlayer> {
  var _playing = false;
  var _position = Duration.zero;
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Kept from the last build: `ref` may not be used once disposed.
  late AudioPlayback _player;

  void _listen() {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      ..add(
        _player.position.listen((position) {
          if (mounted) setState(() => _position = position);
        }),
      )
      ..add(
        _player.playing.listen((playing) {
          if (!mounted) return;
          setState(() {
            _playing = playing;
            // Finished: back to the start for the next listen.
            if (!playing && _position >= widget.recording.duration) {
              _position = Duration.zero;
            }
          });
        }),
      );
  }

  Future<void> _toggle() async {
    _listen();
    try {
      if (_playing) {
        await _player.pause();
      } else {
        final path = await ref
            .read(recordingActionsProvider)
            .pathOf(widget.recording);
        await _player.play(path);
      }
    } on Object catch (error) {
      debugPrint('The recording could not be played: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('The recording could not be played.'),
            ),
          );
      }
    }
  }

  @override
  void didUpdateWidget(RecordingPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new take: start from its beginning.
    if (oldWidget.recording.fileName != widget.recording.fileName) {
      unawaited(_player.stop());
      _position = Duration.zero;
      _playing = false;
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the player for as long as this is on screen.
    _player = ref.watch(audioPlaybackProvider);
    final textTheme = Theme.of(context).textTheme;
    final length = widget.recording.duration;

    final dark = widget.dark;
    return Container(
      key: const ValueKey('recording-player'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: dark ? _stageRaised : AppColors.background,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          IconButton.filled(
            key: const ValueKey('play-recording'),
            tooltip: _playing ? 'Pause' : 'Listen',
            onPressed: _toggle,
            style: dark
                ? IconButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.ink,
                  )
                : null,
            icon: Icon(
              _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                value: length.inMilliseconds == 0
                    ? 0
                    : math.min(
                        1,
                        _position.inMilliseconds / length.inMilliseconds,
                      ),
                minHeight: 6,
                color: dark ? AppColors.accent : null,
                backgroundColor: dark
                    ? const Color(0xFF3E525D)
                    : AppColors.surfaceMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            '${formatRecordingLength(_position)} / '
            '${formatRecordingLength(length)}',
            key: const ValueKey('recording-length'),
            style: dark
                ? const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _stageMuted,
                  )
                : textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// The large round button of the recorder.
class _BigRoundButton extends StatelessWidget {
  const _BigRoundButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: SizedBox.square(
          dimension: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (onTap != null) const _Halo(),
              Material(
                color: onTap == null ? _stageRaised : AppColors.accent,
                shape: const CircleBorder(),
                elevation: 0,
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: Icon(
                      icon,
                      size: 40,
                      color: onTap == null ? _stageMuted : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A peach halo breathing around the start button: tap me.
class _Halo extends StatefulWidget {
  const _Halo();

  @override
  State<_Halo> createState() => _HaloState();
}

class _HaloState extends State<_Halo> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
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
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_controller.value);
        return Container(
          width: 96 + 36 * t,
          height: 96 + 36 * t,
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.35 * (1 - t)),
            shape: BoxShape.circle,
          ),
        );
      },
    ),
  );
}

/// The ring around Lee: a dark track, filled in peach with the time.
class _TimeRing extends CustomPainter {
  const _TimeRing({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ring = rect.deflate(6);
    canvas.drawCircle(
      rect.center,
      ring.width / 2,
      Paint()
        ..color = const Color(0xFF2A3A44)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      ring,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TimeRing old) =>
      old.progress != progress || old.color != color;
}

/// Two teal rings spreading out behind Lee while it listens.
class _Pulses extends StatefulWidget {
  const _Pulses();

  @override
  State<_Pulses> createState() => _PulsesState();
}

class _PulsesState extends State<_Pulses> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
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
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          for (final shift in [0.0, 0.5])
            () {
              final t = (_controller.value + shift) % 1;
              return Transform.scale(
                scale: 0.85 + 0.5 * t,
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    color: AppColors.highlight.withValues(alpha: 0.4 * (1 - t)),
                    shape: BoxShape.circle,
                  ),
                ),
              );
            }(),
        ],
      ),
    ),
  );
}

/// A round button on the dark stage.
class _StageRound extends StatelessWidget {
  const _StageRound({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: const Color(0xFF2A3A44),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 60,
          child: Icon(icon, size: 28, color: AppColors.surface),
        ),
      ),
    ),
  );
}
