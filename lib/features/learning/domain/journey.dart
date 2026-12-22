import '../../grammar/domain/grammar_point.dart';
import '../../practice/domain/practice_storage.dart';
import '../../practice/domain/tutor.dart';
import '../../practice/domain/tutor_units.dart';
import 'personal_repository.dart';

enum JourneyStatus { fresh, active, done }

class JourneyLesson {
  const JourneyLesson(this.point, this.questions, this.status, this.tutorStage);
  final GrammarPoint point;
  final List<CuratedPracticeQuestion> questions;
  final JourneyStatus status;
  final TutorStage? tutorStage;

  bool get hasTutor => findTutor(point.id, point.pattern) != null;
  bool get done => status == JourneyStatus.done;
}

class JourneyChapter {
  const JourneyChapter(this.title, this.lessons);
  final String title;
  final List<JourneyLesson> lessons;
  String get id => lessons.first.point.id;
  int get completed => lessons.where((l) => l.done).length;
  bool get done => lessons.every((l) => l.done);
  JourneyStatus get status => done
      ? JourneyStatus.done
      : lessons.any((l) => l.status != JourneyStatus.fresh)
      ? JourneyStatus.active
      : JourneyStatus.fresh;
  JourneyLesson get next =>
      lessons.where((l) => l.status == JourneyStatus.active).firstOrNull ??
      lessons.where((l) => !l.done).firstOrNull ??
      lessons.first;
}

int journeyPosition(List<JourneyChapter> chapters) {
  final active = chapters.indexWhere((c) => c.status == JourneyStatus.active);
  if (active >= 0) return active;
  final fresh = chapters.indexWhere((c) => !c.done);
  return fresh >= 0 ? fresh : chapters.length - 1;
}

// Stable numeric suffixes of the bundled grammar IDs, independent of catalog order.
// The first point keeps the original tutor and its saved checkpoint on each stop.
const _curriculum = {
  'N5': [
    ('Sở thích và mong muốn', [2, 13, 14, 15, 16, 17, 28, 36, 47]),
    ('Đi lại và xin phép', [4, 18, 19, 20, 21, 22, 23, 24, 49]),
    ('Lời mời và quy tắc', [5, 37, 38, 39, 40, 41, 42, 43, 44]),
    ('Miêu tả cuộc sống', [3, 25, 26, 27, 30, 32, 33, 34, 35]),
    ('Kể chuyện và so sánh', [12, 51, 45, 29, 31, 10, 46, 48, 50]),
  ],
  'N4': [
    ('Dự định và mục tiêu', [8, 80, 81, 82, 54, 77, 79, 86, 87]),
    ('Trải nghiệm và khả năng', [1, 11, 52, 55, 57, 59, 73, 74, 75]),
    ('Điều kiện và nghĩa vụ', [6, 63, 64, 65, 66, 67, 68, 78, 89]),
    ('Lựa chọn và lý do', [7, 61, 62, 69, 70, 71, 72, 76, 88]),
    ('Hành động và lời kể', [9, 53, 56, 58, 60, 83, 84, 85, 90]),
  ],
};

List<JourneyChapter> buildJourney({
  required String level,
  required Iterable<GrammarPoint> points,
  required Map<String, TutorCheckpoint> checkpoints,
  required LearningSummary summary,
  required List<CuratedPracticeQuestion> bank,
  required List<PracticeAttemptEntry> attempts,
}) {
  final catalog = {
    for (final point in points)
      if (point.level == level) point.id: point,
  };
  final questions = <String, List<CuratedPracticeQuestion>>{};
  for (final q in bank) {
    (questions[q.grammarId] ??= []).add(q);
  }
  final answered = <(String, String, int)>{};
  final solved = <(String, String, int)>{};
  for (final attempt in attempts) {
    if (!attempt.isFirstIndependent || attempt.isSkipped) continue;
    final key = (attempt.grammarId, attempt.questionId, attempt.contentVersion);
    answered.add(key);
    if (attempt.isCorrect) solved.add(key);
  }

  JourneyLesson lesson(GrammarPoint point) {
    final id = point.id;
    final stage = findTutor(id, point.pattern) == null
        ? null
        : checkpoints[id]?.stage;
    final status = summary.statusOf(id);
    final quiz = questions[id] ?? const <CuratedPracticeQuestion>[];
    final keys = quiz.map((q) => (id, q.id, q.contentVersion));
    final done =
        stage == TutorStage.complete ||
        status == LearningStatus.mastered ||
        (quiz.isNotEmpty && keys.every(solved.contains));
    final started =
        stage != null ||
        status != LearningStatus.fresh ||
        keys.any(answered.contains);
    return JourneyLesson(
      point,
      quiz,
      done
          ? JourneyStatus.done
          : started
          ? JourneyStatus.active
          : JourneyStatus.fresh,
      stage,
    );
  }

  final chapters = <JourneyChapter>[];
  for (final (title, ids)
      in _curriculum[level] ?? const <(String, List<int>)>[]) {
    final lessons = <JourneyLesson>[];
    for (final n in ids) {
      final point =
          catalog['10000000-0000-0000-0000-${n.toString().padLeft(12, '0')}'];
      if (point != null) lessons.add(lesson(point));
    }
    if (lessons.isNotEmpty) chapters.add(JourneyChapter(title, lessons));
  }
  return chapters;
}
