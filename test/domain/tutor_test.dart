import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/practice/data/local_tutor.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const judge = CheckTai();
  test('Separates morphology, meaning, ambiguity and alternate answers', () {
    expect(judge(TutorStage.weekend, '映画を見ますたいです。'), TutorResult.ending);
    expect(judge(TutorStage.weekend, '映画を見ます。'), TutorResult.missing);
    expect(judge(TutorStage.weekend, '友達に会いたいです。'), TutorResult.correct);
    expect(judge(TutorStage.cafe, '映画を見たいです。'), TutorResult.different);
    for (final input in ['うどんが食べたいです。', 'すしをたべたいです。', '私は たこ焼き を 食べたい です']) {
      expect(judge(TutorStage.cafe, input), TutorResult.correct);
    }
    expect(judge(TutorStage.cafe, '食べたいです'), TutorResult.clarify);
    expect(judge(TutorStage.cafe, '何も食べたくないです'), TutorResult.unknown);
    expect(judge(TutorStage.cafe, '走りたい'), TutorResult.unknown);
    expect(judge(TutorStage.station, '京都へ行きたいです。'), TutorResult.correct);
    expect(judge(TutorStage.shop, '本を買いたいです。'), TutorResult.correct);
  });
  test(
    'Prompted attempts rotate, an independent transfer persists only locally',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final lesson = TutorLesson(LocalTutorStore(db, 'demo', 'a'));
      expect(await lesson.resume(), isNull);
      expect(
        await lesson.advance(TutorStage.weekend, assisted: false),
        TutorStage.cafe,
      );
      expect(
        await lesson.advance(TutorStage.cafe, assisted: true),
        TutorStage.station,
      );
      expect(
        await TutorLesson(LocalTutorStore(db, 'demo', 'a')).resume(),
        TutorStage.station,
      );
      expect(
        await TutorLesson(LocalTutorStore(db, 'demo', 'b')).resume(),
        isNull,
      );
      expect(
        await TutorLesson(LocalTutorStore(db, 'connected', 'a')).resume(),
        isNull,
      );
      expect(
        await lesson.advance(TutorStage.station, assisted: false),
        TutorStage.complete,
      );
      expect(await lesson.resume(), TutorStage.complete);
      expect(
        (await db.select(db.personalRecords).getSingle()).payload,
        'complete',
      );
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );
}
