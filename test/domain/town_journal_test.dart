import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/practice/data/local_tutor.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/world/domain/ramen_visit.dart';
import 'package:bunly/features/world/domain/town_journal.dart';
import 'package:bunly/features/world/domain/town_stop.dart';
import 'package:bunly/features/world/data/local_journal.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Scheduled and regular encounters with Hana share one journal entry',
    () {
      const book = TownJournal({
        TownStop.breakfast: {'2026-12-23'},
        TownStop.supper: {'2026-12-23'},
      });
      expect(book.contacts, 1);
      expect(book.count(TownTrail.picnic), 1);
      expect(book.bond(TownStop.home), 'Đã gặp');
      expect(book.next(TownTrail.picnic), TownStop.shop);
    },
  );
  late AppDatabase db;
  late TutorLesson lesson;
  late LocalJournal journal;
  late RamenVisit visit;
  late DateTime now;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    lesson = TutorLesson(LocalTutorStore(db, 'demo', 'one'));
    now = DateTime(2026, 12, 23);
    journal = LocalJournal(db, 'demo', 'one', now: () => now);
    visit = RamenVisit(lesson, TownStop.ramen, journal);
  });
  tearDown(() => db.close());
  test(
    'Relationships survive reopening, repeat days do not count, isolated local records',
    () async {
      const stop = TownStop.ramen;
      await expectLater(visit.accept('abc'), throwsArgumentError);
      await visit.help();
      expect((await journal.read()).contacts, 0);
      for (var i = 0; i < 2; i++) {
        await visit.accept(stop.prompt.example);
      }
      expect((await journal.read()).bond(stop), 'Đã gặp');
      now = now.add(const Duration(days: 1));
      await visit.accept(stop.prompt.example);
      expect((await journal.read()).bond(stop), 'Quen mặt');
      now = now.add(const Duration(days: 1));
      await visit.accept(stop.prompt.example);
      final saved = await LocalJournal(db, 'demo', 'one').read();
      expect(saved.bond(stop), 'Bạn thân');
      expect(saved.next(TownTrail.outing), TownStop.station);
      expect((await LocalJournal(db, 'demo', 'two').read()).contacts, 0);
      expect((await LocalJournal(db, 'connected', 'one').read()).contacts, 0);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
      expect(await lesson.resume(), TutorStage.station);
    },
  );
  test('Failed journal write rolls back the tutor checkpoint', () async {
    await db.customStatement(
      "CREATE TRIGGER failjournal BEFORE INSERT ON personal_records WHEN NEW.entity_table = 'local_harumachi_v1' BEGIN SELECT RAISE(ABORT, 'test'); END",
    );
    await expectLater(
      visit.accept(TownStop.ramen.prompt.example),
      throwsA(anything),
    );
    expect(await lesson.resume(), isNull);
    expect((await journal.read()).contacts, 0);
  });
  test(
    'Three trails cover all twelve residents once and allow free order',
    () async {
      for (final trail in TownTrail.values) {
        for (final stop in trail.steps.reversed) {
          await visit.at(stop).accept(stop.prompt.example);
        }
        final log = await journal.read();
        expect(log.next(trail), isNull);
        expect(log.count(trail), trail.steps.length);
      }
      expect((await journal.read()).contacts, 12);
      expect((await journal.read()).days.length, 12);
    },
  );
}
