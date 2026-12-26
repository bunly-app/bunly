import 'dart:convert';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../tool/tutor/evaluate.dart';

void main() {
  // Synthetic identifiers and inputs validate arithmetic only, not language quality.
  Map<String, dynamic> row(String id, String split, String gold) => {
    'id': id,
    'split': split,
    'grammarId': taiId,
    'stage': 'weekend',
    'verb': 'verb$id',
    'answer': 'fixture$id',
    'gold': gold,
    'groupId': 'group$id',
    'templateId': 'pattern$id',
    'contextFamily': 'fake',
    'reviewed': true,
    'reviewer': 'fixture',
    'explanation': 'fixture',
    'origin': 'synthetic',
    'rights': 'tests only',
  };
  final rows = [
    row('a', 'train', 'correct'),
    row('b', 'dev', 'ending'),
    row('c', 'test', 'correct'),
    row('d', 'test', 'correct'),
    row('e', 'test', 'ending'),
    row('f', 'test', 'ending'),
  ];
  final predictions = {
    'c': 'correct',
    'd': 'ending',
    'e': 'abstain',
    'f': 'correct',
  };
  test(
    'Abstention stays in recall, false flag and false pass denominators',
    () {
      final report = evaluate(rows, predictions);
      final scores = report['scores'] as Map;
      final hybrid = scores['all/hybrid'] as Map;
      expect(hybrid['coverage'], .75);
      expect(hybrid['falseFlagRate'], .5);
      expect(hybrid['falsePassRate'], .5);
      expect(hybrid['macroF1'], .25);
      expect((scores['all/rules'] as Map)['abstainRate'], 1);
      expect((hybrid['matrix'] as Map)['ending']['abstain'], 1);
      expect(report['missingCoverage'], isNotEmpty);
      expect(jsonEncode(report), isNot(contains('fixture')));
    },
  );
  test(
    'Reject unreviewed or private inputs, duplicate examples and family leaks',
    () {
      for (final change in <Map<String, dynamic>>[
        {'reviewed': false},
        {'origin': 'learner'},
        {'templateId': 'patternc'},
        {'groupId': 'groupc'},
        {'answer': 'fixturec。'},
        {'rights': ''},
        {'id': 'e'},
        {'gold': 'other'},
      ]) {
        expect(
          () => evaluate([
            {...rows.first, ...change},
            ...rows.skip(1),
          ], predictions),
          throwsFormatException,
        );
      }
    },
  );
  test('No test item may be dropped or replaced with development data', () {
    expect(
      () => evaluate(rows, {...predictions}..remove('e')),
      throwsFormatException,
    );
    expect(
      () => evaluate(rows, {...predictions, 'b': 'correct'}),
      throwsFormatException,
    );
    expect(
      () => evaluate(rows.skip(1).toList(), predictions),
      throwsFormatException,
    );
  });
}
