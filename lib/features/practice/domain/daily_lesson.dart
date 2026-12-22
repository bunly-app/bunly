import '../../grammar/domain/grammar_point.dart';
import 'practice_engine.dart';
import 'practice_storage.dart';

enum DailyAction { resume, due, mistakes, marked, scene, practice, browse }

typedef DailyLesson = ({
  DailyAction action,
  List<CuratedPracticeQuestion> questions,
  PracticeSessionSource source,
});

/// A completed pair is evidence of practice, not proof of mastery.
/// Only the current bank version and first independent answers qualify.
bool practicedPairToday(
  List<CuratedPracticeQuestion> pair,
  Iterable<PracticeAttemptEntry> attempts,
  DateTime now,
) {
  if (pair.length != 2 || pair.first.id == pair.last.id) return false;
  final today = now.toLocal();
  return pair.every(
    (q) => attempts.any((a) {
      final local = a.attemptedAt.toLocal();
      return a.isFirstIndependent &&
          !a.isSkipped &&
          a.retryOf == null &&
          a.grammarId == q.grammarId &&
          a.questionId == q.id &&
          a.contentVersion == q.contentVersion &&
          !local.isAfter(today) &&
          local.year == today.year &&
          local.month == today.month &&
          local.day == today.day;
    }),
  );
}

DailyLesson chooseLesson({
  required String level,
  required bool resume,
  required List<CuratedPracticeQuestion> bank,
  required Map<String, GrammarPoint> catalog,
  required List<ReviewStateEntry> due,
  required List<PracticeAttemptEntry> attempts,
  required Iterable<String> marked,
}) {
  DailyLesson simple(DailyAction action) => (
    action: action,
    questions: const [],
    source: PracticeSessionSource.custom,
  );
  if (resume) return simple(DailyAction.resume);
  final available = bank
      .where((q) => catalog.containsKey(q.grammarId))
      .toList();
  final markedIds =
      marked.where((id) => available.any((q) => q.grammarId == id)).toList()
        ..sort();
  for (final source in [
    PracticeSessionSource.dueSrs,
    PracticeSessionSource.weakMistakes,
    PracticeSessionSource.byGrammar,
    PracticeSessionSource.custom,
  ]) {
    if (source == PracticeSessionSource.byGrammar && markedIds.isEmpty) {
      if (marked.isNotEmpty) return simple(DailyAction.browse);
      continue;
    }
    if (source == PracticeSessionSource.custom && level == 'N5') {
      return simple(DailyAction.scene);
    }
    final questions = selectCuratedPracticeQuestions(
      bank: available,
      source: source,
      catalogById: catalog,
      dueReviewStates: due,
      attempts: attempts,
      level: source == PracticeSessionSource.custom ? level : null,
      grammarId: markedIds.firstOrNull,
      maxQuestions: 2,
    );
    if (questions.isNotEmpty) {
      return (
        action: switch (source) {
          PracticeSessionSource.dueSrs => DailyAction.due,
          PracticeSessionSource.weakMistakes => DailyAction.mistakes,
          PracticeSessionSource.byGrammar => DailyAction.marked,
          PracticeSessionSource.custom => DailyAction.practice,
        },
        questions: questions,
        source: source,
      );
    }
    if (source == PracticeSessionSource.dueSrs && due.isNotEmpty ||
        source == PracticeSessionSource.byGrammar) {
      return simple(DailyAction.browse);
    }
  }
  return simple(DailyAction.browse);
}
