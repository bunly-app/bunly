import 'dart:math';
import 'package:flutter/material.dart';

import '../domain/ink_trip.dart';

/// A 360 x 178 landscape. Mountains, bridge and blossoms move at different
/// depths. Only the picture repaints while the learner's ink stays still.
class FujiPainter extends CustomPainter {
  FujiPainter(this.stop, this.motion, {this.night = false})
    : super(repaint: motion);
  final TripStop stop;
  final Animation<double> motion;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.value;
    final ease = Curves.easeInOutCubic.transform(t);
    final travel = stop == TripStop.transport ? ease : 0.0;
    final dawn = stop == TripStop.direction ? ease : 1.0;
    const dark = Color(0xff153e40), ivory = Color(0xfffff2d3);
    const red = Color(0xffd64b2c);
    final paint = Paint()..strokeCap = StrokeCap.round;
    void box(double x, double y, double w, double h, Color c) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = c);
    void dot(double x, double y, double r, Color c) =>
        canvas.drawCircle(Offset(x, y), r, paint..color = c);
    void line(
      double x,
      double y,
      double xx,
      double yy,
      Color c,
      double width,
    ) => canvas.drawLine(
      Offset(x, y),
      Offset(xx, yy),
      paint
        ..color = c
        ..strokeWidth = width,
    );
    void shape(List<double> xy, Color color) {
      final path = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        path.lineTo(xy[i], xy[i + 1]);
      }
      canvas.drawPath(path..close(), paint..color = color);
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 360, size.height / 178);
    final sky = night ? const Color(0xff294961) : const Color(0xff82c7c5);
    const rect = Rect.fromLTWH(0, 0, 360, 120);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            sky,
            night ? const Color(0xffc78376) : const Color(0xffffdcaa),
          ],
        ).createShader(rect),
    );
    if (night) {
      for (var i = 0; i < 31; i++) {
        dot((i * 73) % 360.0, (i * 31) % 69.0, .8, ivory);
      }
    }
    canvas.save();
    canvas.translate(-12 * travel, 0);
    dot(114, 82 - 39 * dawn, 29, night ? ivory : const Color(0xffed6343));
    for (var i = 0; i < 5; i++) {
      final x = 32.0 + 74 * i - 11 * dawn;
      final y = 24.0 + (i * 19) % 41;
      line(x, y, x + 39, y, ivory.withAlpha(160), 2);
      line(x + 17, y - 3, x + 32, y - 3, ivory.withAlpha(140), 4);
    }
    shape([
      24,
      113,
      95,
      92,
      143,
      70,
      190,
      30,
      211,
      30,
      249,
      62,
      308,
      91,
      390,
      112,
    ], const Color(0xff386581));
    shape([
      200,
      34,
      211,
      30,
      249,
      62,
      308,
      91,
      390,
      112,
      211,
      108,
      222,
      91,
      194,
      66,
    ], const Color(0xff284962));
    shape([
      138,
      73,
      190,
      30,
      211,
      30,
      249,
      62,
      263,
      69,
      229,
      57,
      232,
      67,
      204,
      48,
      196,
      62,
      186,
      53,
      160,
      79,
      173,
      55,
    ], ivory);
    for (var i = 0; i < 6; i++) {
      line(
        161 + i * 12,
        72 + i % 2 * 6,
        123 + i * 17,
        97,
        ivory.withAlpha(61),
        1.2,
      );
    }
    for (var i = 0; i < 27; i++) {
      final h = 76 + sin(i * .47) * 10 + sin(i * .8) * 4;
      final x = i * 16.0;
      box(x - 15, h + 16, 31, 40, const Color(0xff387b78));
      dot(x, h + 21, 16, const Color(0xff387b78));
    }
    canvas.restore();
    box(0, 109, 360, 69, const Color(0xff478f93));
    for (var i = 0; i < 45; i++) {
      final x = (i * 73 - 26 * travel) % 380.0 - 20;
      final y = 112 + (i * 17) % 65.0;
      line(x, y, x + 10 + (i % 5) * 6, y, ivory.withAlpha(99), 1.2);
    }
    for (var i = 0; i < 7; i++) {
      final x = i * 76.0 - 52 * travel - 20;
      box(x, 135, 10, 43, dark);
      line(x + 5, 161, x + 35, 134, dark, 4);
      line(x + 5, 161, x - 26, 134, dark, 4);
      line(x, 143, x, 174, ivory.withAlpha(110), 1.5);
    }
    box(0, 127, 360, 10, dark);
    box(0, 129, 360, 2, const Color(0xffb3895d));
    for (var i = 0; i < 5; i++) {
      final x = i * 107.0 - 48 * travel + 14;
      line(x, 83, x, 127, dark, 2);
      line(x - 4, 89, x + 10, 89, dark, 1.5);
    }
    line(0, 85, 360, 85, dark, 1);
    line(0, 91, 360, 91, dark, 1);
    final engine = switch (stop) {
      TripStop.direction => 75.0,
      TripStop.transport => 75 + 397 * travel,
      TripStop.photo => 308.0,
    };
    for (var i = 0; i < 3; i++) {
      final x = engine - 90 * (i + 1);
      box(x + 6, 121, 72, 6, dark);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 96, 88, 27),
          const Radius.circular(5),
        ),
        paint..color = ivory,
      );
      box(x + 1, 115, 86, 6, red);
      box(x + 8, 94, 58, 3, dark);
      for (var j = 0; j < 6; j++) {
        box(x + 5 + j * 13, 100, 10, 11, dark);
        box(x + 6 + j * 13, 101, 7, 6, const Color(0xff749ba4));
      }
      if (i == 0) {
        box(x + 79, 100, 9, 13, dark);
        dot(x + 85, 118, 2, ivory);
      }
    }
    for (var i = 0; i < 10; i++) {
      final x = (i * 51 - 170 * travel) % 450.0 - 40;
      final y = 163.0 + (i * 17) % 18;
      dot(x, y + 14, 26, dark);
      dot(x - 8, y + 4, 14, const Color(0xff22594d));
    }
    // Near branch and blossom clusters frame the train.
    line(365, 43, 315, 21, dark, 6);
    line(315, 21, 261, 9, dark, 3);
    line(319, 23, 290, 38, dark, 2.5);
    for (var i = 0; i < 39; i++) {
      final x = 268 + (i * 37) % 97.0;
      final y = (x - 260) * .32 + sin(i * 3.4) * 13 + 6;
      dot(
        x,
        y,
        4.0 + i % 5,
        i % 2 == 0 ? const Color(0xffffb7a6) : const Color(0xffffdbc7),
      );
    }
    for (var i = 0; i < 3; i++) {
      final x = 34 + i * 21.0 + 28 * dawn - 46 * travel;
      final y = 24 + sin(i * 1.4) * 9 - 11 * dawn;
      line(x - 4, y, x, y + 2, dark, 1.3);
      line(x, y + 2, x + 3, y - 1, dark, 1.3);
    }
    if (t > 0 && t < 1) {
      for (var i = 0; i < 32; i++) {
        final x = 340 - (i * 47) % 305 - 130 * t + sin(i + t * 7) * 21;
        final y = -12 + (180 * t + i * 45) % 201;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(i + 7 * t);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 7, height: 3.5),
          paint..color = const Color(0xffffc8b5).withValues(alpha: sin(pi * t)),
        );
        canvas.restore();
      }
    }
    if (stop == TripStop.photo) {
      for (final x in [28.0, 332.0]) {
        for (final y in [19.0, 159.0]) {
          line(x, y, x + (x < 180 ? 19 : -19), y, ivory, 2.5);
          line(x, y, x, y + (y < 89 ? 13 : -13), ivory, 2.5);
        }
      }
      if (t > 0 && t < 1) {
        box(
          0,
          0,
          360,
          178,
          ivory.withValues(
            alpha: .8 * pow(max(0, 1 - (t - .24).abs() * 6), 2).toDouble(),
          ),
        );
      }
      if (t > .45) {
        final r = Curves.easeOutBack.transform((t - .45) / .55);
        canvas.save();
        canvas.translate(301, 130);
        canvas.rotate(-.17);
        canvas.scale(r);
        dot(0, 0, 25, red);
        canvas.drawCircle(
          Offset.zero,
          21,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ivory,
        );
        line(-10, 0, -3, 7, ivory, 4);
        line(-3, 7, 11, -8, ivory, 4);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FujiPainter old) =>
      old.stop != stop || old.motion != motion || old.night != night;
}
