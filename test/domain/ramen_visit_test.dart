import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/practice/data/local_tutor.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/world/domain/ramen_visit.dart';
import 'package:bunly/features/world/domain/town_stop.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late TutorLesson lesson;
  late RamenVisit visit;
  const answer = 'うどんを食べたいです。';
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    lesson = TutorLesson(LocalTutorStore(db, 'demo', 'learner'));
    visit = RamenVisit(lesson);
  });
  tearDown(() => db.close());
  test(
    'Flower festival unlock requires transfer, not just help or practice',
    () async {
      expect(TownStop.festivalOpen(await lesson.progress()), isFalse);
      await visit.help();
      await visit.accept(answer);
      expect(TownStop.festivalOpen(await lesson.progress()), isFalse);
      expect(
        TownStop.forLesson(taiId, await lesson.resume()),
        TownStop.station,
      );
      await visit.at(TownStop.station).accept('京都へ行きたいです。');
      expect(TownStop.festivalOpen(await lesson.progress()), isTrue);
      expect(TownStop.values.map((s) => s.host).toSet().length, 12);
      expect(TownStop.values.map((s) => s.place).toSet().length, 7);
    },
  );
  test(
    'Daily activities follow time while the primary quests remain selectable',
    () {
      expect(TownStop.home.activity(5), TownStop.breakfast);
      expect(TownStop.home.activity(11), isNull);
      expect(TownStop.home.activity(23), TownStop.supper);
      expect(TownStop.library.activity(17), TownStop.study);
      expect(TownStop.library.activity(18), isNull);
      expect(TownStop.haru.activity(0), TownStop.sweets);
      expect(TownStop.sweets.guest, TownStop.haru);
      expect(TownStop.home.guest, isNull);
    },
  );
  for (final place in TownStop.values) {
    test(
      'First visit and help at ${place.name} never certify transfer',
      () async {
        final active = visit.at(place);
        expect(active.check(place.prompt.example), TutorResult.correct);
        expect(active.check('xyz'), isNot(TutorResult.correct));
        await active.help();
        expect(
          await active.accept(place.prompt.example),
          VisitOutcome.practice,
        );
        expect(await lesson.resume(place.id), place.stage.afterHelp);
        expect(
          await active.accept(place.prompt.example),
          VisitOutcome.practice,
        );
        expect(await lesson.resume(place.id), place.stage.afterHelp);
        expect(await db.select(db.syncOutbox).get(), isEmpty);
      },
    );
    test(
      'Independent ${place.name} response updates only the pending lesson',
      () async {
        final active = visit.at(place);
        expect(
          await active.accept(place.prompt.example),
          VisitOutcome.practice,
        );
        expect(await lesson.resume(place.id), place.stage.afterHelp);
        expect((await lesson.progress()).keys, [place.id]);
        if (place.stage == TutorStage.weekend) return;
        await lesson.store.save(place.id, (
          stage: place.stage,
          assisted: false,
        ));
        expect(
          await active.accept(place.prompt.example),
          VisitOutcome.transferred,
        );
        expect(await active.accept(place.prompt.example), VisitOutcome.replay);
      },
    );
  }
  test(
    'Travel from restaurant to station transfers the pending skill',
    () async {
      await visit.accept(answer);
      final station = visit.at(TownStop.station);
      expect(station.check(answer), TutorResult.different);
      expect(await station.accept('京都へ行きたいです。'), VisitOutcome.transferred);
      expect(await lesson.resume(), TutorStage.complete);
    },
  );

  test(
    'Học then World transfers the same skill exactly once without storing text',
    () async {
      await lesson.advance(TutorStage.weekend, assisted: false);
      expect(await visit.accept(answer), VisitOutcome.transferred);
      expect(await lesson.resume(), TutorStage.complete);
      expect(await visit.accept(answer), VisitOutcome.replay);
      await visit.help();
      expect(await lesson.resume(), TutorStage.complete);
      final row = await db.select(db.personalRecords).getSingle();
      expect(row.payload, 'complete');
      expect(await db.select(db.syncOutbox).get(), isEmpty);
      expect(
        await TutorLesson(LocalTutorStore(db, 'demo', 'other')).resume(),
        isNull,
      );
      expect(
        await TutorLesson(LocalTutorStore(db, 'connected', 'learner')).resume(),
        isNull,
      );
    },
  );
  test(
    'World first is practice. A second visit cannot replace a station turn',
    () async {
      expect(await visit.accept(answer), VisitOutcome.practice);
      expect(await lesson.resume(), TutorStage.station);
      await lesson.markHelp(taiId, TutorStage.station);
      await visit.help();
      await visit.accept(answer);
      expect(await visit.read(), (stage: TutorStage.station, assisted: true));
      await lesson.advance(TutorStage.station, assisted: false);
      expect(await lesson.resume(), TutorStage.shop);
      await lesson.advance(TutorStage.shop, assisted: false);
      expect(await visit.accept(answer), VisitOutcome.replay);
    },
  );
  test(
    'World help survives reopen, both directions block a copied answer',
    () async {
      await visit.help();
      expect((await visit.read())?.assisted, isTrue);
      await lesson.advance(TutorStage.cafe, assisted: false);
      expect(await lesson.resume(), TutorStage.station);
      await lesson.markHelp(taiId, TutorStage.cafe);
      expect(await RamenVisit(lesson).accept(answer), VisitOutcome.practice);
      expect(await lesson.resume(), TutorStage.station);
    },
  );
  test('Wrong intent, malformed and unknown answers never write', () async {
    expect(visit.check('京都に行きたいです。'), TutorResult.different);
    expect(visit.check('そばを食べますたいです。'), TutorResult.ending);
    for (final sentence in ['京都へ行きたいです。', 'abc', '食べたい', '']) {
      await expectLater(visit.accept(sentence), throwsArgumentError);
    }
    expect(await visit.read(), isNull);
  });
}
