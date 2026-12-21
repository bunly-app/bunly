import 'dart:io';
import 'package:bunly/features/practice/domain/scene_session.dart';

// Fixed schema of the project's unquoted CSV. Print only IDs and verdicts.
void main() {
  final rows = File(
    'documents/planning/bunly-72h/cases.csv',
  ).readAsLinesSync().skip(1);
  for (final line in rows) {
    final f = line.split(',');
    if (f[2] != 'coach') continue;
    final verdict = SceneTurn.values.byName(f[3]).judge(f[4]);
    final issue = switch (verdict) {
      SceneIssue.actor => 'wrong_actor',
      SceneIssue.action => 'wrong_action',
      SceneIssue.form => 'te_form',
      _ => verdict.name,
    };
    final move = switch (verdict) {
      SceneIssue.none => 'advance',
      SceneIssue.uncertain => 'show_example',
      _ => 'retry',
    };
    stdout.writeln(
      '${f.first} $move $issue ${move == f[5] && issue == f[6] ? "match" : "review"}',
    );
  }
}
