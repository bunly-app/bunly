/// Explicit conversion only. Unrecognized tokens leave the entire draft intact.
final _kana = <String, String>{
  for (final row in const [
    ' あいうえお',
    'kかきくけこ',
    'sさしすせそ',
    'tたちつてと',
    'nなにぬねの',
    'hはひふへほ',
    'mまみむめも',
    'rらりるれろ',
    'gがぎぐげご',
    'zざじずぜぞ',
    'dだぢづでど',
    'bばびぶべぼ',
    'pぱぴぷぺぽ',
  ])
    for (var i = 0; i < 5; i++) row[0].trim() + 'aiueo'[i]: row[i + 1],
  'shi': 'し',
  'ji': 'じ',
  'chi': 'ち',
  'tsu': 'つ',
  'fu': 'ふ',
  'wa': 'わ',
  'wo': 'を',
  'ya': 'や',
  'yu': 'ゆ',
  'yo': 'よ',
  '-': 'ー',
  '.': '。',
  ',': '、',
  for (final pair in const {
    'ky': 'き',
    'sh': 'し',
    'ch': 'ち',
    'ny': 'に',
    'hy': 'ひ',
    'my': 'み',
    'ry': 'り',
    'gy': 'ぎ',
    'j': 'じ',
    'by': 'び',
    'py': 'ぴ',
  }.entries)
    for (var i = 0; i < 3; i++) pair.key + 'auo'[i]: pair.value + 'ゃゅょ'[i],
};

String? hiraganaCandidate(String draft) {
  final text = draft.trim().toLowerCase();
  if (!RegExp(r'[a-z]').hasMatch(text)) return null;
  final out = StringBuffer();
  for (var i = 0; i < text.length;) {
    final c = text[i];
    final next = i + 1 < text.length ? text[i + 1] : '';
    if (c.trim().isEmpty) {
      i++;
      continue;
    }
    if (c == 'n' && (next.isEmpty || !'aiueoy'.contains(next))) {
      out.write('ん');
      i += next == "'" || (next == 'n' && i + 2 == text.length) ? 2 : 1;
      continue;
    }
    if (c == next && 'kgsztdhbpmrfcj'.contains(c)) {
      out.write('っ');
      i++;
      continue;
    }
    if (c.codeUnitAt(0) > 127) {
      out.write(c);
      i++;
      continue;
    }
    var length = 3;
    while (length > 0 &&
        (i + length > text.length ||
            !_kana.containsKey(text.substring(i, i + length)))) {
      length--;
    }
    if (length == 0) return null;
    out.write(_kana[text.substring(i, i + length)]);
    i += length;
  }
  return out.toString();
}
