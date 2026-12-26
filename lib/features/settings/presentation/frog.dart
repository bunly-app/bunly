import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/companion.dart';

enum FrogMood { smile, wink, joy, love }

/// Keep the accessory on the same 100-unit square as the transparent PNG.
class Frog extends StatelessWidget {
  const Frog(
    this.hat, {
    super.key,
    required this.size,
    this.mood,
    this.lift = 0,
  });
  final Headwear hat;
  final double size;
  final FrogMood? mood;
  final double lift;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      foregroundPainter: _HeadwearPainter(hat),
      painter: mood == null ? null : _HoppingFrog(mood!, lift),
      child: mood != null
          ? null
          : Image.asset(
              'assets/images/bunly_frog.png',
              cacheWidth: 512,
              excludeFromSemantics: true,
            ),
    ),
  );
}

// The map character has articulated feet and a waving arm. The hat uses the
// same coordinates as the static companion on the customization screen.
class _HoppingFrog extends CustomPainter {
  const _HoppingFrog(this.mood, this.lift);
  final FrogMood mood;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const ink = Color(0xff312012);
    const green = Color(0xffd9f3a5);
    const rose = Color(0xffff6879);
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void shape(Path path, Color fill, {bool outline = true}) {
      canvas.drawPath(path, Paint()..color = fill);
      if (outline) canvas.drawPath(path, pen);
    }

    void oval(
      double x,
      double y,
      double w,
      double h,
      Color color, {
      bool outline = true,
    }) {
      shape(
        Path()
          ..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)),
        color,
        outline: outline,
      );
    }

    void heart(double x, double y, double scale) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(scale);
      shape(
        Path()
          ..moveTo(0, 4)
          ..cubicTo(-9, -2, -3, -6, 0, -3)
          ..cubicTo(3, -6, 9, -2, 0, 4),
        rose,
        outline: false,
      );
      canvas.restore();
    }

    if (mood == FrogMood.love) {
      heart(13, 31 - lift * 5, 1.8);
      heart(84, 19 - lift * 5, 1.3);
    }
    for (final side in [-1, 1]) {
      canvas.save();
      canvas.translate(50 + side * (13 + 4 * lift), 86 + 3 * lift);
      canvas.rotate(side * lift * .6);
      oval(0, 0, 13, 8, const Color(0xffbcdf74));
      canvas.restore();
    }
    oval(50, 69, 43, 39, green);
    oval(50, 74, 31, 24, const Color(0xfffff6d6), outline: false);
    canvas.save();
    canvas.translate(32, 64);
    canvas.rotate(.45 + lift * 1.6 + (mood == FrogMood.wink ? 1.7 : 0));
    oval(0, 5, 10, 17, green);
    canvas.restore();
    shape(
      Path()
        ..moveTo(30, 34)
        ..cubicTo(30, 20, 47, 20, 48, 31)
        ..lineTo(52, 31)
        ..cubicTo(53, 20, 70, 20, 70, 34)
        ..cubicTo(92, 52, 75, 65, 50, 65)
        ..cubicTo(25, 65, 8, 52, 30, 34),
      green,
    );
    for (final x in [39.0, 61.0]) {
      final cheek = Offset(x < 50 ? 31 : 69, 46);
      canvas.drawCircle(
        cheek,
        7,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xffffa1a0), Color(0x00ffaaaa)],
          ).createShader(Rect.fromCircle(center: cheek, radius: 7)),
      );
      if (mood == FrogMood.joy || (mood == FrogMood.wink && x < 50)) {
        canvas.drawPath(
          Path()
            ..moveTo(x - 3, 33)
            ..quadraticBezierTo(x, 28, x + 3, 33),
          pen,
        );
      } else {
        oval(x, 32, 4.3, 5, ink, outline: false);
      }
    }
    if (mood == FrogMood.joy) {
      shape(
        Path()
          ..moveTo(43, 42)
          ..lineTo(57, 42)
          ..cubicTo(56, 55, 44, 55, 43, 42),
        rose,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(41, 43)
          ..quadraticBezierTo(45, 50, 50, 44)
          ..quadraticBezierTo(55, 50, 59, 43),
        pen,
      );
    }
    canvas.translate(62, 71);
    canvas.rotate(-.24);
    shape(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10, -12, 20, 23),
          const Radius.circular(3),
        ),
      ),
      const Color(0xffffe17a),
    );
    canvas.drawLine(
      const Offset(-7, -9),
      const Offset(7, -9),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2,
    );
    canvas.drawRect(const Rect.fromLTWH(-6, 12, 4, 4), Paint()..color = rose);
    oval(10, 0, 10, 12, green);
  }

  @override
  bool shouldRepaint(_HoppingFrog old) => old.mood != mood || old.lift != lift;
}

class _HeadwearPainter extends CustomPainter {
  const _HeadwearPainter(this.hat);
  final Headwear hat;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const ink = Color(0xff302314);
    const honey = Color(0xffffca52);
    final line = Paint()
      ..color = ink
      ..strokeWidth = 1.55
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void draw(Path shape, Color color) {
      canvas.drawPath(shape, Paint()..color = color);
      canvas.drawPath(shape, line);
    }

    void oval(double x, double y, double w, double h, Color color) {
      draw(
        Path()
          ..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)),
        color,
      );
    }

    switch (hat) {
      case Headwear.none:
        return;
      case Headwear.explorer:
        canvas.translate(49, 25);
        canvas.rotate(-0.09);
        oval(0, -15, 5, 4, honey);
        draw(
          Path()
            ..moveTo(-17, 0)
            ..cubicTo(-16, -21, 15, -21, 17, 0)
            ..close(),
          const Color(0xffffe19a),
        );
        canvas.drawPath(
          Path()
            ..moveTo(-6, -1)
            ..quadraticBezierTo(-6, -12, 0, -15)
            ..quadraticBezierTo(6, -13, 6, -1),
          Paint()
            ..color = const Color(0xffce964a)
            ..strokeWidth = 1
            ..style = PaintingStyle.stroke,
        );
        draw(
          Path()
            ..moveTo(-16, -5)
            ..quadraticBezierTo(0, -7, 16, -5)
            ..lineTo(17, 0)
            ..lineTo(-17, 0)
            ..close(),
          const Color(0xffbf7646),
        );
        draw(
          Path()
            ..moveTo(-22, 1)
            ..quadraticBezierTo(-20, -5, 0, -4)
            ..quadraticBezierTo(20, -4, 22, 1)
            ..quadraticBezierTo(24, 5, 19, 4)
            ..quadraticBezierTo(0, 0, -19, 4)
            ..quadraticBezierTo(-24, 5, -22, 1),
          const Color(0xffffe6ac),
        );
      case Headwear.blossom:
        canvas.translate(32, 25);
        for (var i = 0; i < 5; i++) {
          canvas.rotate(math.pi * 2 / 5);
          draw(
            Path()
              ..moveTo(-2, 1)
              ..cubicTo(-12, -9, 0, -15, 0, -10)
              ..cubicTo(4, -15, 10, -5, 2, 1),
            const Color(0xffffabb7),
          );
        }
        oval(0, 0, 7, 7, honey);
      case Headwear.leaf:
        canvas.drawPath(
          Path()
            ..moveTo(50, 31)
            ..quadraticBezierTo(53, 22, 48, 16),
          line,
        );
        draw(
          Path()
            ..moveTo(51, 22)
            ..quadraticBezierTo(49, 6, 66, 7)
            ..quadraticBezierTo(67, 21, 51, 22),
          const Color(0xff8cd766),
        );
        draw(
          Path()
            ..moveTo(50, 21)
            ..quadraticBezierTo(33, 24, 33, 10)
            ..quadraticBezierTo(49, 7, 50, 21),
          const Color(0xffb6ea65),
        );
      case Headwear.beret:
        canvas.translate(45, 23);
        canvas.rotate(-0.24);
        oval(0, -12, 4, 7, const Color(0xffd43a3a));
        draw(
          Path()
            ..moveTo(-15, 2)
            ..cubicTo(-34, -8, -1, -16, 12, -11)
            ..quadraticBezierTo(26, -7, 15, 2)
            ..close(),
          const Color(0xffff6962),
        );
        draw(
          Path()
            ..moveTo(-15, 2)
            ..quadraticBezierTo(0, -1, 15, 2)
            ..lineTo(14, 5)
            ..quadraticBezierTo(0, 3, -15, 5)
            ..close(),
          const Color(0xffd14640),
        );
      case Headwear.crown:
        draw(
          Path()
            ..moveTo(38, 25)
            ..lineTo(34, 10)
            ..lineTo(44, 16)
            ..lineTo(50, 5)
            ..lineTo(56, 16)
            ..lineTo(66, 10)
            ..lineTo(62, 25)
            ..quadraticBezierTo(50, 22, 38, 25),
          honey,
        );
        for (final point in const [
          Offset(34, 10),
          Offset(50, 5),
          Offset(66, 10),
        ]) {
          oval(point.dx, point.dy, 4, 4, honey);
        }
        oval(50, 18, 5, 5, const Color(0xffff7360));
    }
  }

  @override
  bool shouldRepaint(_HeadwearPainter oldDelegate) => oldDelegate.hat != hat;
}
