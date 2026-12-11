import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../motion/motion.dart';

/// Lets a swipe from the left edge, to the right, go back with [onBack], as
/// on iOS, on a page that has nothing beneath it to swipe back to (a page
/// opened on its own, such as an English session or a deep link), or
/// between the steps of one page (the welcome).
///
/// The page follows the finger a little, and a round arrow grows at the
/// edge: let go past it to go back, before it to stay.
///
/// Where the page can be popped, the system's own back swipe already does
/// this, so nothing is added.
class EdgeSwipeBack extends StatefulWidget {
  const EdgeSwipeBack({
    super.key,
    required this.onBack,
    required this.child,
    this.enabled = true,
  });

  /// How wide the strip along the left edge is where the swipe starts.
  static const double edgeWidth = 28;

  /// How far, or how fast, the swipe must go to count.
  static const double minDistance = 80;
  static const double minVelocity = 400;

  final VoidCallback onBack;
  final Widget child;

  /// False where there is nowhere to go back to.
  final bool enabled;

  @override
  State<EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<EdgeSwipeBack> {
  var _dragged = 0.0;
  var _dragging = false;
  var _armed = false;

  void _update(double dx) {
    final dragged = (_dragged + dx).clamp(0.0, 400.0);
    final armed = dragged > EdgeSwipeBack.minDistance;
    // A tap in the hand when it is far enough to go back.
    if (armed && !_armed) Haptics.selection();
    setState(() {
      _dragged = dragged;
      _armed = armed;
    });
  }

  void _end(DragEndDetails details) {
    final fast = (details.primaryVelocity ?? 0) > EdgeSwipeBack.minVelocity;
    final back = _dragged > EdgeSwipeBack.minDistance || fast;
    setState(() {
      _dragging = false;
      _dragged = 0;
      _armed = false;
    });
    if (back) widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || (Navigator.maybeOf(context)?.canPop() ?? false)) {
      return widget.child;
    }
    final motion = motionOn(context);
    final progress = (_dragged / EdgeSwipeBack.minDistance).clamp(0.0, 1.0);
    final duration = _dragging || !motion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Stack(
      children: [
        // The page, following the finger a little.
        AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(
            motion ? (_dragged * 0.35).clamp(0.0, 70.0) : 0,
            0,
            0,
          ),
          child: widget.child,
        ),
        // The round arrow at the edge, growing as the swipe goes.
        if (_dragging)
          Positioned(
            left: 8 + 24 * progress,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: progress,
                  child: Transform.scale(
                    scale: 0.6 + 0.4 * progress,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _armed ? AppColors.ink : AppColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.lifted,
                      ),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 26,
                        color: _armed ? AppColors.surface : AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: EdgeSwipeBack.edgeWidth,
          child: GestureDetector(
            key: const ValueKey('edge-swipe-back'),
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => setState(() {
              _dragged = 0;
              _dragging = true;
              _armed = false;
            }),
            onHorizontalDragUpdate: (details) => _update(details.delta.dx),
            onHorizontalDragEnd: _end,
            onHorizontalDragCancel: () => setState(() {
              _dragging = false;
              _dragged = 0;
              _armed = false;
            }),
          ),
        ),
      ],
    );
  }
}
