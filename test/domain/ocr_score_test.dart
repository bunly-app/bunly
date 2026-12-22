import 'package:flutter_test/flutter_test.dart';
import '../../tool/ocr/score.dart';

void main() {
  final manifest = [
    for (final g in groups)
      for (int i = 0; i < 6; i++)
        <String, dynamic>{
          'id': '$g$i',
          'source': 'source-$g$i',
          'target': i == 0 ? '東 京' : '駅',
          'reviewed': true,
          'tuned': false,
          'rights': 'fixture',
          'group': g,
        },
  ];
  final runs = [
    for (final row in manifest)
      for (final mode in {...modes, 'full'})
        <String, dynamic>{
          'id': row['id'],
          'target': row['target'],
          'read': mode == 'full'
              ? 'junk'
              : row['target'] == '東 京'
              ? ''
              : '駅',
          'ms': 20,
          'mode': mode,
        },
  ];
  test(
    'CER is length-weighted, includes empty recognitions and ignores full-page substring runs',
    () {
      final summary = score(manifest, runs);
      final stats = summary['all/crop'] as Map;
      expect(stats['exact'], 25);
      expect(stats['characters'], 35);
      expect(stats['edits'], 10);
      expect(stats['cer'], closeTo(10 / 35, .0001));
      expect(summary.containsKey('all/full'), isFalse);
      expect((summary['station/guided'] as Map)['needsEdit'], 1);
    },
  );
  test('Do not hide omissions, duplicates or tuning in a holdout report', () {
    expect(() => score(manifest, runs.skip(1)), throwsFormatException);
    expect(() => score(manifest, [...runs, runs.first]), throwsFormatException);
    for (final patch in [
      {'source': manifest.last['source']},
      {'tuned': true},
      {'reviewed': false},
      {'rights': ''},
      {'group': 'station2'},
    ]) {
      expect(
        () => score([
          {...manifest.first, ...patch},
          ...manifest.skip(1),
        ], runs),
        throwsFormatException,
      );
    }
    expect(
      () => score(manifest, [
        {...runs.first, 'target': 'wrong'},
        ...runs.skip(1),
      ]),
      throwsFormatException,
    );
  });
}
