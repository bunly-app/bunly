class SignReading {
  const SignReading(
    this.title,
    this.goal,
    this.reference,
    this.translation,
    this.box,
    this.degrees,
    this.negative,
    this.credit, {
    this.contrast = false,
  });
  final String title, goal, reference, translation, credit;
  final (double, double, double, double) box;
  final double degrees;
  final bool negative;
  final bool contrast;
  String get asset => 'assets/ocr/real${streetSigns.indexOf(this)}.jpg';
}

const streetSigns = [
  SignReading(
    'Ga Tokyo',
    'Tìm tên ga bằng kanji',
    '東京',
    'Tokyo',
    (.298, .343, .535, .442),
    8,
    false,
    'そらみみ · CC BY-SA 3.0',
  ),
  SignReading(
    'Lối đi bộ',
    'Đọc lời nhắc dưới hình',
    '通り抜けご遠慮ください。',
    'Vui lòng không đi tắt qua đây.',
    (.177, .55, .70, .838),
    0,
    false,
    'mexican 2000 · CC BY-SA 2.0',
  ),
  SignReading(
    'Sân ga',
    'Đọc hàng chữ sáng trên nền đen',
    '電車がはいってきます、白線までさがってください。',
    'Tàu đang vào ga. Hãy lùi lại tới vạch trắng.',
    (.045, .207, .583, .38),
    -5,
    true,
    'Adam Kent · CC BY 2.0',
  ),
  SignReading(
    'Khu đất riêng',
    'Tách tiếng Nhật khỏi các ngôn ngữ khác',
    '私有地につき立入りご遠慮ください',
    'Đây là đất tư nhân. Vui lòng không vào.',
    (.345, .290, .645, .425),
    0,
    false,
    'Kzaral · CC BY 2.0',
    contrast: true,
  ),
];

/// Minimum edits over Unicode code points. Spaces and line wrapping are ignored.
/// Only for authored reference signs, never for grading personal photos.
int signDistance(String reference, String reading, {bool withinPage = false}) {
  List<int> letters(String text) =>
      text.replaceAll(RegExp(r'[\s　]'), '').runes.toList();
  final a = letters(reference), b = letters(reading);
  var row = List<int>.generate(b.length + 1, (i) => withinPage ? 0 : i);
  for (var i = 0; i < a.length; i++) {
    final next = [i + 1];
    for (var j = 0; j < b.length; j++) {
      final insert = next[j] + 1, drop = row[j + 1] + 1;
      final change = row[j] + (a[i] == b[j] ? 0 : 1);
      final minGap = insert < drop ? insert : drop;
      next.add(change < minGap ? change : minGap);
    }
    row = next;
  }
  return withinPage ? row.reduce((x, y) => x < y ? x : y) : row.last;
}
