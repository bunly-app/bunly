import 'dart:math';

typedef InkPoint = Point<double>;
typedef InkStroke = List<InkPoint>;

enum TripStop {
  direction(
    'へ',
    '富士山',
    '行きます。',
    'Tôi đi đến núi Phú Sĩ.',
    'へ chỉ hướng đi. Khi là trợ từ, へ đọc là “e”.',
  ),
  transport(
    'で',
    '電車',
    '行きます。',
    'Tôi đi bằng tàu điện.',
    'で cho biết bạn di chuyển bằng gì.',
  ),
  photo(
    'の',
    '富士山',
    '写真です。',
    'Đây là ảnh núi Phú Sĩ.',
    'の nối hai danh từ. 富士山の写真 là ảnh núi Phú Sĩ.',
  );

  const TripStop(
    this.kana,
    this.before,
    this.after,
    this.translation,
    this.explanation,
  );
  final String kana, before, after, translation, explanation;
  String get sentence => '$before$kana$after';

  String correction(TripStop picked) => switch ((this, picked)) {
    (TripStop.transport, TripStop.direction) =>
      'へ chỉ hướng đi. Ở đây tàu là phương tiện.',
    (TripStop.direction, TripStop.transport) =>
      'で chỉ phương tiện đi lại. Phú Sĩ là điểm đến.',
    (TripStop.photo, _) => 'Cần nối “Phú Sĩ” với “bức ảnh”.',
    (_, TripStop.photo) =>
      'の thường nối hai danh từ. Phía sau là động từ 行きます.',
    _ => explanation,
  };

  // Normalized brush paths for the three lesson characters, in stroke order.
  List<InkStroke> get guide => switch (this) {
    TripStop.direction => const [
      [
        Point(12, 52),
        Point(16, 54),
        Point(21, 51),
        Point(36, 35),
        Point(41, 31),
        Point(45, 31),
        Point(51, 35),
        Point(66, 49),
        Point(77, 58),
        Point(89, 65),
      ],
    ],
    TripStop.transport => const [
      [
        Point(12, 29),
        Point(17, 31),
        Point(32, 28),
        Point(60, 23),
        Point(79, 20),
        Point(67, 23),
        Point(55, 30),
        Point(46, 39),
        Point(40, 50),
        Point(39, 59),
        Point(42, 67),
        Point(48, 73),
        Point(56, 77),
        Point(68, 80),
      ],
      [Point(66, 39), Point(73, 47)],
      [Point(77, 34), Point(84, 42)],
    ],
    TripStop.photo => const [
      [
        Point(51, 22),
        Point(50, 32),
        Point(46, 44),
        Point(39, 58),
        Point(31, 68),
        Point(25, 72),
        Point(20, 72),
        Point(16, 66),
        Point(15, 55),
        Point(18, 44),
        Point(25, 34),
        Point(35, 26),
        Point(46, 22),
        Point(57, 21),
        Point(68, 24),
        Point(78, 31),
        Point(84, 41),
        Point(86, 52),
        Point(84, 63),
        Point(79, 71),
        Point(70, 77),
        Point(58, 81),
      ],
    ],
  };
}

/// Deliberately closed vocabulary. Resample by distance, not event rate.
/// Compare normalized coordinates while preserving aspect ratio and direction.
class ReadTripInk {
  const ReadTripInk();

  TripStop? call(List<InkStroke> ink) {
    if (ink.isEmpty || ink.length > 3 || ink.any((s) => s.length < 2)) {
      return null;
    }
    final stroke = ink.first;
    if (ink.expand((s) => s).any((p) => !p.x.isFinite || !p.y.isFinite)) {
      return null;
    }
    final bounds = Rectangle.fromPoints(
      Point(
        stroke.map((p) => p.x).reduce(min),
        stroke.map((p) => p.y).reduce(min),
      ),
      Point(
        stroke.map((p) => p.x).reduce(max),
        stroke.map((p) => p.y).reduce(max),
      ),
    );
    if (bounds.width < 24 || bounds.height < 10) return null;
    if (ink.length == 3) {
      final dots = ink.skip(1).toList();
      for (final mark in dots) {
        if (mark.first.x < bounds.left + bounds.width * .45 ||
            mark.first.x > bounds.right + bounds.width * .45 ||
            mark.first.y < bounds.top - bounds.height * .45 ||
            mark.first.y > bounds.top + bounds.height * .65 ||
            mark.first.distanceTo(mark.last) > bounds.width * .48) {
          return null;
        }
      }
      if (dots.first.first.distanceTo(dots.last.first) < bounds.width * .045) {
        return null;
      }
    }
    final observed = _sample(stroke);
    for (final stop in TripStop.values) {
      if (stop.guide.length != ink.length) continue;
      if (stop == TripStop.direction &&
          (stroke.last.x <= stroke.first.x ||
              min(stroke.first.y, stroke.last.y) - bounds.top <
                  bounds.height * .23)) {
        continue;
      }
      final expected = _sample(stop.guide.first);
      var error = 0.0;
      for (var i = 0; i < observed.length; i++) {
        error += observed[i].distanceTo(expected[i]);
      }
      if (error / observed.length < (stop == TripStop.direction ? .19 : .225)) {
        return stop;
      }
    }
    return null;
  }

  List<InkPoint> _sample(InkStroke stroke) {
    final distances = [0.0];
    for (var i = 1; i < stroke.length; i++) {
      distances.add(distances.last + stroke[i].distanceTo(stroke[i - 1]));
    }
    final xs = stroke.map((p) => p.x);
    final ys = stroke.map((p) => p.y);
    final origin = Point(xs.reduce(min), ys.reduce(min));
    final scale = max(xs.reduce(max) - origin.x, ys.reduce(max) - origin.y);
    final result = <InkPoint>[];
    var j = 1;
    for (var i = 0; i <= 31; i++) {
      final d = distances.last * (i / 31);
      while (j < stroke.length - 1 && distances[j] < d) {
        j++;
      }
      final length = distances[j] - distances[j - 1];
      final t = length == 0 ? 0.0 : (d - distances[j - 1]) / length;
      final p = stroke[j - 1] + (stroke[j] - stroke[j - 1]) * t;
      result.add((p - origin) * (1 / scale));
    }
    return result;
  }
}
