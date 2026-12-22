// Offline comparison for reviewed, authored fixtures. Reads no learner storage.
import 'dart:convert';
import 'dart:io';

import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/domain/tutor_units.dart';

const _labels = {'correct', 'ending', 'missing', 'different', 'clarify'};
const _splits = {'train', 'dev', 'test'};

String _value(Map row, String key) {
  final value = row[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing $key');
  }
  return value.trim();
}

String _baseline(TutorResult result) => switch (result) {
  TutorResult.negativeWish ||
  TutorResult.permissionInsteadOfBan ||
  TutorResult.banInsteadOfPermission ||
  TutorResult.choiceInsteadOfObligation ||
  TutorResult.obligationInsteadOfChoice => 'different',
  TutorResult.unknown => 'abstain',
  _ => result.name,
};

class _Score {
  final counts = <String, Map<String, int>>{};
  int total = 0, abstained = 0, falseFlags = 0, falsePass = 0;
  void add(String gold, String predicted) {
    final row = counts[gold] ??= {};
    row[predicted] = (row[predicted] ?? 0) + 1;
    total++;
    if (predicted == 'abstain') abstained++;
    if (gold == 'correct' && predicted != 'correct' && predicted != 'abstain') {
      falseFlags++;
    }
    if (gold != 'correct' && predicted == 'correct') falsePass++;
  }

  Map<String, Object?> report() {
    int support(String label) =>
        counts[label]?.values.fold<int>(0, (a, b) => a + b) ?? 0;
    final f1 = <String, double>{};
    for (final label in _labels) {
      final tp = counts[label]?[label] ?? 0;
      final predictions = counts.values.fold<int>(
        0,
        (sum, row) => sum + (row[label] ?? 0),
      );
      final denom = support(label) + predictions;
      if (support(label) > 0) f1[label] = 2 * tp / denom;
    }
    final correct = support('correct');
    return {
      'n': total,
      'matrix': counts,
      'f1': f1,
      'macroF1': f1.values.reduce((a, b) => a + b) / f1.length,
      'absentLabels': _labels.where((key) => support(key) == 0).toList(),
      'abstainRate': abstained / total,
      'coverage': (total - abstained) / total,
      'falseFlagRate': correct == 0 ? null : falseFlags / correct,
      'falsePassRate': correct == total ? null : falsePass / (total - correct),
    };
  }
}

Map<String, Object> evaluate(
  List<Map<String, dynamic>> rows,
  Map<String, dynamic> predictions,
) {
  final ids = <String>{}, sentences = <String>{}, testIds = <String>{};
  final partitions = <String, String>{};
  final splitCounts = <String, int>{};
  final scores = <String, _Score>{};
  final trainVerbs = <String, Set<String>>{},
      testVerbs = <String, Set<String>>{};
  final labels = <String, Set<String>>{};
  for (final row in rows) {
    final id = _value(row, 'id'),
        split = _value(row, 'split'),
        target = _value(row, 'grammarId');
    final unit = tutorById[target];
    final stage = TutorStage.values
        .where((s) => s.name == row['stage'] && s != TutorStage.complete)
        .firstOrNull;
    final answer = _value(row, 'answer'),
        gold = _value(row, 'gold'),
        verb = _value(row, 'verb');
    if (!ids.add(id) ||
        unit == null ||
        stage == null ||
        !_splits.contains(split) ||
        !_labels.contains(gold)) {
      throw const FormatException(
        'Invalid identity, target, task, label or split',
      );
    }
    if (row['reviewed'] != true ||
        !{'authored', 'synthetic'}.contains(row['origin'])) {
      throw const FormatException(
        'Require reviewed authored or synthetic content',
      );
    }
    for (final k in ['rights', 'reviewer', 'explanation', 'contextFamily']) {
      _value(row, k);
    }
    final normalized = normalizeTutor(answer);
    if (normalized.isEmpty || !sentences.add(normalized)) {
      throw const FormatException('Duplicate or empty normalized answer');
    }
    for (final k in ['groupId', 'templateId']) {
      final key = '$k/${_value(row, k)}';
      if ((partitions[key] ??= split) != split) {
        throw const FormatException('Related variants cross splits');
      }
    }
    splitCounts[split] = (splitCounts[split] ?? 0) + 1;
    (labels['$target/$split'] ??= {}).add(gold);
    if (split == 'train') (trainVerbs[target] ??= {}).add(verb);
    if (split != 'test') continue;
    (testVerbs[target] ??= {}).add(verb);
    testIds.add(id);
    final prediction = _value(predictions, id);
    if (!_labels.contains(prediction) && prediction != 'abstain') {
      throw const FormatException('Unexpected model label');
    }
    final rule = _baseline(unit.check(stage, answer));
    for (final key in ['all', target]) {
      (scores['$key/rules'] ??= _Score()).add(gold, rule);
      (scores['$key/hybrid'] ??= _Score()).add(gold, prediction);
    }
  }
  if (!splitCounts.keys.toSet().containsAll(_splits) ||
      testIds.length != predictions.length) {
    throw const FormatException(
      'Need three splits and exactly one prediction for every test item',
    );
  }
  return {
    'splits': splitCounts,
    'missingCoverage': [
      for (final target in tutorById.keys)
        for (final split in _splits)
          if (!(labels['$target/$split'] ?? <String>{}).containsAll(_labels))
            '$target/$split',
    ],
    'noUnseenVerb': [
      for (final target in tutorById.keys)
        if ((testVerbs[target] ?? <String>{})
            .difference(trainVerbs[target] ?? <String>{})
            .isEmpty)
          target,
    ],
    'scores': {
      for (final entry in scores.entries) entry.key: entry.value.report(),
    },
  };
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'dart tool/tutor/evaluate.dart reviewed.json predictions.json',
    );
    exitCode = 64;
    return;
  }
  try {
    final rows = (jsonDecode(File(args[0]).readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    final predictions =
        jsonDecode(File(args[1]).readAsStringSync()) as Map<String, dynamic>;
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert(evaluate(rows, predictions)),
    );
  } on FormatException {
    stderr.writeln(
      'Invalid evaluation data. Check review, IDs, group leakage and prediction coverage.',
    );
    exitCode = 65;
  } on TypeError {
    stderr.writeln('Expected a list of fixtures and a prediction object.');
    exitCode = 65;
  }
}
