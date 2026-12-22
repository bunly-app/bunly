import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A short, local burst. Never takes input or holds up the next action.
class MilestoneBurst extends StatelessWidget {
  const MilestoneBurst({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });
  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    const length = 1350;
    return TweenAnimationBuilder<double>(
      duration: delay + const Duration(milliseconds: length),
      tween: Tween(begin: -delay.inMilliseconds / length, end: 1),
      child: child,
      builder: (context, progress, body) => Stack(
        children: [
          body!,
          if (progress > 0 && progress < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _Confetti(progress)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  const _Confetti(this.time);
  final double time;

  static const colors = [
    Color(0xffffbc2d),
    Color(0xffff759b),
    Color(0xff34bc85),
    Color(0xff68baf3),
    Color(0xffb191ed),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final random = math.Random(27);
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 44; i++) {
      final t = (time - random.nextDouble() * .18).clamp(0.0, 1.0);
      final vx = .08 + random.nextDouble() * .56;
      final vy = 1.15 + random.nextDouble() * 1.25;
      final spin = (random.nextDouble() - .5) * 20;
      final x = (.03 + vx * t) * size.width;
      final y = (.65 - vy * t + 2.3 * t * t) * size.height;
      if (t == 0 || y > size.height + 10) continue;
      paint.color = colors[i % colors.length].withValues(
        alpha: ((1 - time) * 4).clamp(0.0, 1.0),
      );
      canvas.save();
      canvas.translate(i.isEven ? x : size.width - x, y);
      canvas.rotate(spin * t);
      if (i % 4 == 0) {
        canvas.drawCircle(Offset.zero, 3, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: 3 + 2 * math.cos(spin * t),
              height: 9,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti oldDelegate) => oldDelegate.time != time;
}
