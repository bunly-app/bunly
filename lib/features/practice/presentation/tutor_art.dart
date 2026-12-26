import 'package:flutter/material.dart';

enum _Scene { cinema, station, cafe, shop, study, gallery, street, home }

_Scene _scene(String place) => switch (place) {
  'Bảo tàng' => _Scene.gallery,
  'Thư viện' ||
  'Lớp học' ||
  'Sân trường' ||
  'Hiệu sách' ||
  'Phòng thi' ||
  'Câu lạc bộ' ||
  'Sau giờ học' => _Scene.study,
  'Cuối tuần' || 'Rạp phim' => _Scene.cinema,
  'Ở quán ăn' || 'Quán ăn' || 'Quán cà phê' || 'Ẩm thực' => _Scene.cafe,
  'Ở nhà' || 'Buổi tối' => _Scene.home,
  'Cửa hàng' || 'Mua sắm' || 'Đi chợ' => _Scene.shop,
  'Tại nhà ga' ||
  'Trên tàu' ||
  'Sân ga' ||
  'Nhà ga' ||
  'Ga đến' ||
  'Trước chuyến đi' ||
  'Quầy vé' => _Scene.station,
  _ => _Scene.street,
};

class TutorArt extends StatelessWidget {
  const TutorArt({super.key, required this.place, this.compact = false});
  final String place;
  final bool compact;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: place,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: compact ? 3.4 : 2.5,
        child: CustomPaint(painter: _Street(_scene(place))),
      ),
    ),
  );
}

/// Layered paper landscape with a different shopfront for each conversation.
class _Street extends CustomPainter {
  const _Street(this.stage);
  final _Scene stage;
  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    const green = Color(0xff174b43),
        cream = Color(0xfffff2d6),
        red = Color(0xffb94e33),
        ochre = Color(0xffeca554);
    final p = Paint();
    void box(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double r = 0,
    ]) => c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      p..color = color,
    );
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, p..color = color);
    c.scale(size.width / 360, size.height / 138);
    box(0, 0, 360, 138, const Color(0xfff1dfba));
    dot(83, 44, 29, const Color(0xffed9063));
    box(3, 38, 54, 5, cream, 4);
    box(60, 55, 82, 5, cream, 4);
    c.drawPath(
      Path()
        ..moveTo(0, 95)
        ..lineTo(118, 32)
        ..lineTo(201, 91)
        ..lineTo(360, 65)
        ..lineTo(360, 138)
        ..lineTo(0, 138)
        ..close(),
      p..color = const Color(0xff91b4a0),
    );
    c.drawPath(
      Path()
        ..moveTo(93, 45)
        ..lineTo(118, 32)
        ..lineTo(142, 49)
        ..lineTo(120, 43)
        ..lineTo(114, 47)
        ..close(),
      p..color = cream,
    );
    for (int i = 0; i < 12; i++) {
      final h = (i % 4) * 6.0 + 24;
      box(i * 16.0, 111 - h, 14, h, const Color(0xff628779));
      box(i * 16.0 + 4, 116 - h, 5, 5, cream);
    }
    box(0, 109, 360, 29, const Color(0xffddb486));
    box(198, 19, 152, 96, green);
    box(191, 13, 166, 9, green, 2);
    for (int i = 0; i < 4; i++) {
      box(207 + i * 35, 53, 31, 57, ochre);
      box(210 + i * 35, 57, 25, 44, cream);
    }
    if (stage == _Scene.street) {
      // A torii on a wooded approach.
      box(189, 0, 171, 109, const Color(0xfff1dfba));
      for (int i = 0; i < 7; i++) {
        dot(
          202 + i * 27,
          85 - (i % 3) * 9,
          33,
          i.isEven ? const Color(0xff628779) : const Color(0xff91b4a0),
        );
      }
      box(188, 96, 172, 14, green);
      for (final x in [222.0, 316.0]) {
        box(x, 28, 12, 93, red);
        box(x - 2, 106, 16, 16, green);
      }
      box(199, 45, 152, 7, red);
      box(209, 23, 132, 8, red);
      box(194, 17, 162, 7, green, 3);
      box(267, 29, 15, 19, ochre);
    } else if (stage == _Scene.study) {
      box(204, 24, 140, 86, const Color(0xff85573d));
      for (int row = 0; row < 3; row++) {
        for (int i = 0; i < 17; i++) {
          final h = 14.0 + (i * 3 + row * 5) % 10;
          box(
            207 + i * 8,
            49 + row * 28 - h,
            6,
            h,
            [ochre, cream, green, red][(i + row) % 4],
            1,
          );
        }
        box(202, 49 + row * 28, 144, 4, ochre);
      }
      box(255, 47, 40, 56, green, 2);
      box(259, 51, 32, 48, cream);
      box(274, 53, 2, 43, green);
    } else if (stage == _Scene.gallery) {
      box(196, 21, 156, 93, cream);
      for (final x in [203.0, 310.0]) {
        box(x, 28, 27, 80, ochre);
        box(x + 5, 32, 17, 72, cream);
      }
      box(234, 28, 72, 69, green);
      box(238, 32, 64, 61, const Color(0xff91b4a0));
      dot(275, 55, 16, red);
      c.drawPath(
        Path()
          ..moveTo(238, 90)
          ..lineTo(258, 60)
          ..lineTo(280, 81)
          ..lineTo(302, 70)
          ..lineTo(302, 93)
          ..lineTo(238, 93)
          ..close(),
        p..color = cream,
      );
      box(192, 108, 160, 7, green);
      box(188, 116, 168, 6, green);
    } else if (stage == _Scene.home) {
      box(191, 30, 166, 10, red);
      for (int i = 0; i < 4; i++) {
        box(210 + i * 35, 75, 25, 3, ochre);
        box(221 + i * 35, 57, 3, 44, ochre);
      }
      box(197, 104, 156, 10, green);
      dot(327, 94, 12, green);
      box(317, 103, 20, 14, red, 2);
    } else if (stage == _Scene.shop) {
      for (int i = 0; i < 8; i++) {
        box(192 + i * 21, 22, 21, 29, i.isOdd ? cream : red, 4);
      }
      box(197, 88, 155, 26, green);
      for (int i = 0; i < 5; i++) {
        final x = 205 + i * 29.0;
        box(x + 4, 65, 13, 12, green, 5);
        box(x + 7, 68, 7, 8, cream, 4);
        box(x, 72, 21, 21, i.isOdd ? red : ochre, 2);
      }
      box(193, 92, 162, 5, cream);
    } else if (stage == _Scene.cinema) {
      box(192, 26, 164, 27, red, 3);
      for (int i = 0; i < 14; i++) {
        dot(198 + i * 11.5, 30, 1.6, cream);
        dot(198 + i * 11.5, 49, 1.6, cream);
      }
      for (int i = 0; i < 3; i++) {
        box(244 + i * 23, 34, 16, 11, cream, 1);
      }
      box(211, 62, 23, 31, green);
      dot(223, 74, 7, red);
      box(316, 62, 23, 31, red);
      dot(327, 78, 8, ochre);
    } else if (stage == _Scene.station) {
      dot(274, 35, 14, cream);
      box(273, 26, 2, 11, green);
      box(273, 35, 8, 2, green);
      box(180, 70, 180, 43, cream, 10);
      box(180, 96, 180, 5, red);
      for (int i = 0; i < 6; i++) {
        box(188 + i * 30, 75, 22, 16, green, 3);
      }
    } else {
      for (int i = 0; i < 6; i++) {
        box(
          201 + i * 24,
          26,
          22,
          37,
          stage == _Scene.cafe ? red : const Color(0xff457468),
          3,
        );
      }
      box(191, 88, 169, 31, green);
      box(189, 87, 171, 5, ochre);
      for (int i = 0; i < 3; i++) {
        dot(223 + i * 48, 77, 10, [red, ochre, green][i]);
        box(210 + i * 48, 76, 26, 11, cream, 5);
      }
      dot(193, 55, 12, red);
      box(187, 42, 12, 3, green);
    }
    for (int i = 0; i < 2; i++) {
      final x = 104 + i * 39.0, y = 76 + i * 7.0;
      dot(x, y, 12, green);
      dot(x + 5, y + 3, 9, const Color(0xfff6c18a));
      dot(x - 2, y - 4, 10, green);
      dot(x + 11, y + 2, 1.2, green);
      box(x - 8, y + 30, 6, 44, green);
      box(x + 3, y + 30, 6, 44, green);
      box(x - 13, y + 12, 27, 32, i == 0 ? green : red, 9);
      box(x - 14, y + 19, 15, 22, i == 0 ? ochre : cream, 4);
    }
    box(17, 30, 5, 95, green);
    box(17, 28, 25, 4, green);
    box(31, 31, 13, 18, cream, 4);
    dot(351, 121, 24, const Color(0xff4a7961));
    dot(330, 132, 17, green);
    dot(13, 128, 20, green);
  }

  @override
  bool shouldRepaint(_Street old) => old.stage != stage;
}
