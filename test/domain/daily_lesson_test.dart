import 'dart:convert';
import 'dart:io';
import 'package:bunly/features/grammar/data/grammar_mapper.dart';
import 'package:bunly/features/analysis/domain/on_device_grammar_detector.dart';
import 'package:bunly/features/practice/domain/practice_engine.dart';
import 'package:bunly/features/practice/domain/practice_storage.dart';
import 'package:bunly/features/practice/domain/daily_lesson.dart';
import 'package:flutter_test/flutter_test.dart';

List<Map<String, dynamic>> read(String s) =>
    (jsonDecode(File('assets/data/$s.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
void main() {
  final catalog = {for (var g in read('grammar').map(grammarFromJson)) g.id: g};
  final bank =
      read('practice_questions')
          .map(
            (q) => CuratedPracticeQuestion(
              id: q['id'],
              grammarId: q['grammar_id'],
              contentVersion: q['content_version'],
              type: PracticeBankType.parse(q['question_type']),
              prompt: q['prompt'],
              options: (q['options'] as List?)?.cast<String>() ?? [],
              acceptedAnswers:
                  (q['accepted_answers'] as List?)?.cast<String>() ?? [],
              correctOptionIndex: q['correct_option_index'],
              explanationVi: q['explanation_vi'],
            ),
          )
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));

  DailyLesson choose(
    String level, {
    bool resume = false,
    List<ReviewStateEntry> due = const [],
    List<String> marked = const [],
  }) => chooseLesson(
    level: level,
    resume: resume,
    bank: bank,
    catalog: catalog,
    due: due,
    attempts: const [],
    marked: marked,
  );
  ReviewStateEntry review(String id) => ReviewStateEntry(
    grammarId: id,
    stage: 1,
    dueAt: DateTime.utc(2025),
    updatedAt: DateTime.utc(2025),
  );
  test('profile switch N5 to N4 selects only appropriate defaults', () {
    expect(choose('N5').action, DailyAction.scene);
    final next = choose('N4');
    expect(next.action, DailyAction.practice);
    expect(next.questions.map((q) => catalog[q.grammarId]!.level), [
      'N4',
      'N4',
    ]);
    expect(choose('N3').action, DailyAction.browse);
    for (final level in ['N5', 'N4']) {
      final custom = selectCuratedPracticeQuestions(
        bank: bank,
        source: PracticeSessionSource.custom,
        catalogById: catalog,
        dueReviewStates: [],
        attempts: [],
        level: level,
      );
      expect(custom, isNotEmpty);
      expect(custom.every((q) => catalog[q.grammarId]!.level == level), isTrue);
    }
  });
  test('resume then due sorted by id then explicit review then new lesson', () {
    final ids = bank.map((q) => q.grammarId).toSet().toList()..sort();
    final due = [review(ids.last), review(ids.first)];
    expect(choose('N5', resume: true, due: due).action, DailyAction.resume);
    expect(
      choose('N5', due: due, marked: [ids.last]).questions.first.grammarId,
      ids.first,
    );
    expect(choose('N5', due: due.reversed.toList()).action, DailyAction.due);
    expect(
      choose('N5', marked: ['missing', ids.last]).action,
      DailyAction.marked,
    );
    expect(choose('N5', due: [review('missing')]).action, DailyAction.browse);
  });
  test('cold and hard are not desire, a verb still matches', () {
    bool desire(String s) => const OnDeviceGrammarDetector()
        .detect(s, catalog.values.toList())
        .matches
        .any((m) => m.point.pattern.contains('たい'));
    expect(desire('この水は冷たいです。'), isFalse);
    expect(desire('このパンはかたいです。'), isFalse);
    expect(desire('日本語を勉強したいです。'), isTrue);
  });
}
