import 'dart:convert';
import 'dart:io';

import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/grammar/data/grammar_mapper.dart';
import 'package:bunly/features/grammar/domain/grammar_catalog.dart';
import 'package:bunly/features/grammar/domain/grammar_repository.dart';
import 'package:bunly/features/learning/domain/journey.dart';
import 'package:bunly/features/learning/domain/personal_repository.dart';
import 'package:bunly/features/practice/data/local_practice_storage_repository.dart';
import 'package:bunly/features/practice/domain/practice_storage.dart';
import 'package:bunly/features/practice/presentation/practice_screen.dart';
import 'package:bunly/features/learning/presentation/journey_map.dart';
import 'package:bunly/features/learning/presentation/journey_bubble.dart';
import 'package:bunly/features/learning/presentation/milestone_burst.dart';
import 'package:bunly/features/practice/presentation/frog_coach.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/domain/tutor_units.dart';
import 'package:bunly/features/settings/data/local_companion_store.dart';
import 'package:bunly/features/settings/domain/companion.dart';
import 'package:bunly/features/settings/presentation/frog.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_practice_storage.dart';
import 'app_test.dart' show WidgetLearning;

class _Catalog implements GrammarRepository {
  @override
  Future<GrammarCatalog> load() async => GrammarCatalog(
    (jsonDecode(File('assets/data/grammar.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>()
        .map(grammarFromJson),
    origin: GrammarOrigin.source,
  );
}

class _Store implements CompanionStore {
  Companion value = const Companion();
  @override
  Future<Companion> read() async => value;
  @override
  Future<void> write(Companion pet) async {
    value = pet;
  }
}

class _Lessons implements TutorStore {
  final records = <String, TutorCheckpoint>{
    taiId: (stage: TutorStage.cafe, assisted: false),
  };
  @override
  Future<Map<String, TutorCheckpoint>> readAll() async => Map.of(records);
  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    records[id] = point;
  }
}

final _bank =
    (jsonDecode(File('assets/data/practice_questions.json').readAsStringSync())
            as List)
        .cast<Map<String, dynamic>>()
        .map(practiceQuestionFromJson)
        .toList();

Future<List<JourneyChapter>> _chapters(
  String level, {
  Map<String, TutorCheckpoint> checkpoints = const {},
  List<PracticeAttemptEntry> attempts = const [],
  Map<String, LearningStatus> statuses = const {},
}) async => buildJourney(
  level: level,
  points: (await _Catalog().load()).points.reversed,
  checkpoints: checkpoints,
  summary: LearningSummary({}, statuses),
  bank: _bank,
  attempts: attempts,
);

PracticeAttemptEntry _correct(
  CuratedPracticeQuestion q, {
  bool independent = true,
  bool skip = false,
  int? version,
}) => PracticeAttemptEntry(
  attemptId: q.id,
  questionId: q.id,
  grammarId: q.grammarId,
  contentVersion: version ?? q.contentVersion,
  sessionId: 'chapter',
  isFirstIndependent: independent,
  isSkipped: skip,
  isCorrect: !skip,
  attemptedAt: DateTime.utc(2026, 1, 1),
);

void main() {
  test('CustomizeCompanion rejects empty and overly long names', () async {
    final store = _Store();
    final useCase = CustomizeCompanion(store);
    expect(
      () => useCase.save('   ', Headwear.leaf),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => useCase.save('a' * (Companion.maxNameLength + 1), Headwear.leaf),
      throwsA(isA<FormatException>()),
    );
    expect((await useCase.load()).name, 'Cốm');
    await useCase.save('a' * Companion.maxNameLength, Headwear.leaf);
    expect((await useCase.load()).name, 'a' * Companion.maxNameLength);
  });

  testWidgets(
    'a milestone jumps and paints a short burst without blocking taps',
    (t) async {
      var tapped = false;
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: GestureDetector(
                onTap: () => tapped = true,
                child: const FrogCoach('Xong!', tone: CoachTone.finish),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      expect(t.widget<Frog>(find.byType(Frog)).lift, greaterThan(0));
      final paints = find.descendant(
        of: find.byType(MilestoneBurst),
        matching: find.byType(CustomPaint),
      );
      final active = paints.evaluate().length;
      await t.tap(find.text('Xong!'));
      expect(tapped, isTrue);
      await t.pumpAndSettle();
      expect(t.widget<Frog>(find.byType(Frog)).lift, 0);
      expect(paints.evaluate().length, active - 1);
    },
  );

  testWidgets(
    'reduced motion keeps the happy expression without a jump or confetti',
    (t) async {
      await t.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(body: FrogCoach('Xong!', tone: CoachTone.finish)),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      final frog = t.widget<Frog>(find.byType(Frog));
      expect(frog.mood, FrogMood.joy);
      expect(frog.lift, 0);
      expect(
        find.descendant(
          of: find.byType(FrogCoach),
          matching: find.byType(TweenAnimationBuilder<double>),
        ),
        findsNothing,
      );
      expect(find.text('Xong!'), findsOneWidget);
    },
  );
  test(
    'all 90 patterns and 180 questions appear exactly once, independent of catalog order',
    () async {
      final ids = <String>{}, questions = <String>{};
      for (final level in ['N5', 'N4']) {
        final chapters = await _chapters(level);
        expect(chapters.length, 5);
        for (final c in chapters) {
          expect(c.lessons.length, 9);
          expect(c.next.hasTutor, isTrue);
          for (final l in c.lessons) {
            expect(l.point.level, level);
            expect(ids.add(l.point.id), isTrue);
            expect(l.questions.length, 2);
            for (final q in l.questions) {
              expect(questions.add(q.id), isTrue);
            }
          }
        }
      }
      expect(ids.length, 90);
      expect(questions.length, 180);
    },
  );

  test(
    'only completed lessons count, and the first unfinished chapter resumes',
    () async {
      final fresh = await _chapters('N5');
      final part = fresh.first.lessons[1].questions;
      final progress = await _chapters(
        'N5',
        checkpoints: {
          taiId: (stage: TutorStage.complete, assisted: false),
          fresh[2].id: (stage: TutorStage.shop, assisted: false),
        },
        attempts: [
          _correct(part.first),
          _correct(part.last, independent: false),
          _correct(part.last, skip: true),
          _correct(part.last, version: 99),
        ],
      );
      expect(progress.first.completed, 1);
      expect(progress.first.next.point.id, part.first.grammarId);
      expect(journeyPosition(progress), 0);
      final complete = await _chapters(
        'N5',
        statuses: {
          for (final c in fresh.take(2))
            for (final l in c.lessons) l.point.id: LearningStatus.mastered,
        },
      );
      expect(journeyPosition(complete), 2);
      final all = await _chapters('N5', attempts: _bank.map(_correct).toList());
      expect(all.every((c) => c.done), isTrue);
      expect(journeyPosition(all), 4);
    },
  );

  testWidgets('lesson bubbles fit N4 on narrow screens and with large type', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final units = await _chapters('N4');
    var starts = 0;
    for (final scale in [1.0, 2.0]) {
      for (var i = 0; i < units.length; i++) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SingleChildScrollView(
                  child: JourneyMap(
                    availableHeight: 668,
                    chapters: units,
                    selected: i,
                    visible: true,
                    pet: const Companion(),
                    onSelect: (_) {},
                    onStart: () => starts++,
                    onDetails: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text(units[i].next.point.pattern), findsOneWidget);
        expect(find.text('Chặng ${i + 1}'), findsOneWidget);
        final button = find.byKey(const ValueKey('journey-start'));
        await t.ensureVisible(button);
        await t.tap(button);
        expect(t.takeException(), isNull);
      }
    }
    expect(starts, units.length * 2);
  });

  testWidgets('map follows taps in both directions and redirects mid-hop', (
    t,
  ) async {
    final units = await _chapters('N5');
    var selected = 0;
    var reduced = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, update) => MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: SizedBox(
                width: 360,
                height: 680,
                child: JourneyMap(
                  availableHeight: 680,
                  onStart: () {},
                  onDetails: () {},
                  chapters: units,
                  selected: selected,
                  visible: true,
                  pet: const Companion(),
                  onSelect: (i) => update(() => selected = i),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Finder stone(int i) => find.byKey(ValueKey('journey-${units[i].id}'));
    final frog = find.byKey(const ValueKey('journey-frog'));
    final offset = t.getCenter(frog) - t.getCenter(stone(0));
    void landed(int i) {
      final target = offset + t.getCenter(stone(i));
      expect((t.getCenter(frog) - target).distance, lessThan(.01));
      expect(selected, i);
      expect(find.text(units[i].next.point.pattern), findsOneWidget);
      expect(find.text('Bắt đầu học'), findsOneWidget);
      final balloon = t.getRect(find.byType(JourneyBubble));
      for (var j = 0; j < units.length; j++) {
        expect(balloon.overlaps(t.getRect(stone(j))), isFalse);
      }
      expect(find.byType(MilestoneBurst), findsNothing);
    }

    await t.tap(stone(4));
    await t.pump();
    await t.pump(const Duration(milliseconds: 680));
    expect(find.byType(JourneyBubble), findsNothing);
    expect(t.widget<Frog>(find.byType(Frog)).lift, greaterThan(0));
    final midway = t.getCenter(frog);
    await t.tap(stone(0));
    await t.pump();
    expect(t.getCenter(frog), midway);
    await t.pumpAndSettle();
    landed(0);
    for (final i in [4, 3, 1, 2]) {
      await t.tap(stone(i));
      await t.pumpAndSettle();
      landed(i);
    }
    await t.tap(stone(2));
    await t.pump();
    await t.pump(const Duration(milliseconds: 240));
    expect(t.widget<Frog>(find.byType(Frog)).lift, greaterThan(0));
    await t.pumpAndSettle();
    landed(2);
    reduced = true;
    await t.tap(stone(4));
    await t.pump();
    landed(4);
  });
  test(
    'companion preferences are local and scoped by owner and mode',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final useCase = CustomizeCompanion(LocalCompanionStore(db, 'demo', 'A'));
      await expectLater(
        () => useCase.save(' ', Headwear.none),
        throwsFormatException,
      );
      await useCase.save(' Kẹo ', Headwear.blossom);
      await useCase.save(' Lá ', Headwear.leaf);
      final saved = await LocalCompanionStore(db, 'demo', 'A').read();
      expect(saved.name, 'Lá');
      expect(saved.hat, Headwear.leaf);
      expect((await LocalCompanionStore(db, 'demo', 'B').read()).name, 'Cốm');
      expect((await LocalCompanionStore(db, 'other', 'A').read()).name, 'Cốm');
      expect((await db.select(db.personalRecords).get()).length, 1);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );

  testWidgets('edit, cancel, journey levels, resume and return to daily lesson', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final pet = _Store();
    final lessons = _Lessons();
    final bank = FakePracticeStorageRepository(initialQuestions: _bank);
    addTearDown(bank.dispose);
    final learning = WidgetLearning();
    addTearDown(learning.changes.close);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          learningRepositoryProvider.overrideWithValue(learning),
          practiceStorageRepositoryProvider.overrideWithValue(bank),
          grammarRepositoryProvider.overrideWithValue(_Catalog()),
          tutorLessonProvider.overrideWithValue(TutorLesson(lessons)),
          customizeCompanionProvider.overrideWithValue(CustomizeCompanion(pet)),
        ],
        child: const BunlyApp(),
      ),
    );
    await t.pumpAndSettle();
    Future<void> press(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> back() async {
      await t.pageBack();
      await t.pumpAndSettle();
    }

    final editor = find.byKey(const ValueKey('edit-companion'));
    await press(editor);
    await t.enterText(find.byKey(const ValueKey('companion-name')), 'Đậu');
    await press(find.text('Hoa đào'));
    await press(find.text('Lưu thay đổi'));
    expect(find.text('Hành trình của Đậu'), findsOneWidget);
    expect(find.text('Đậu'), findsNWidgets(2));
    for (final frog in t.widgetList<Frog>(find.byType(Frog))) {
      expect(frog.hat, Headwear.blossom);
    }
    await press(editor);
    await press(find.text('Mầm xanh'));
    await back();
    expect(pet.value.hat, Headwear.blossom);
    expect(find.byType(JourneyMap), findsOneWidget);
    expect(find.text('Chỉ mẫu đã lưu'), findsNothing);
    await press(find.text('Kho ngữ pháp'));
    expect(find.byType(JourneyMap), findsNothing);
    expect(find.text('90 mẫu'), findsOneWidget);
    expect(find.text('N5 (45)'), findsOneWidget);
    expect(find.text('Chỉ mẫu đã lưu'), findsOneWidget);
    await press(find.text('N4 (45)'));
    expect(find.text('N4 · 〜たことがある'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Hành trình của Đậu'), findsOneWidget);
    await press(find.text('Sổ học'));
    await press(find.text('Đến kho ngữ pháp'));
    expect(find.text('90 mẫu'), findsOneWidget);
    expect(find.byType(JourneyMap), findsNothing);
    await press(find.text('Về bài hôm nay'));
    final search = find.byKey(const ValueKey('grammar-search'));
    await press(search);
    expect(t.widget<TextField>(search).focusNode!.hasFocus, isTrue);
    await t.enterText(search, 'ことができる');
    await t.pumpAndSettle();
    await press(find.textContaining('· 〜ことができる'));
    expect(find.text('Chi tiết ngữ pháp'), findsOneWidget);
    await press(find.byKey(const ValueKey('tutor-start')));
    expect(find.text('Đặt câu với 〜ことができる'), findsOneWidget);
    await back();
    await back();
    await press(find.text('Về bài hôm nay'));
    await press(find.text('N4'));
    await press(
      find.byKey(
        ValueKey(
          'journey-${tutorUnits.firstWhere((u) => u.pattern == "〜たことがある").id}',
        ),
      ),
    );
    final expand = find.byTooltip('Mở hành trình toàn màn hình');
    await press(expand);
    expect(find.text('Hành trình Phú Sĩ'), findsOneWidget);
    expect(find.text('〜たことがある'), findsOneWidget);
    await back();
    expect(find.text('〜たことがある'), findsOneWidget);
    await press(find.byKey(const ValueKey('journey-start')));
    expect(find.text('Đặt câu với 〜たことがある'), findsOneWidget);
    await back();
    expect(lessons.records.length, 1);
    await press(find.text('N5'));
    await press(expand);
    expect(find.text('Hoàn thành 0/5'), findsOneWidget);
    await press(find.text('N4'));
    expect(find.text('〜つもりだ'), findsOneWidget);
    await press(
      find.byKey(
        ValueKey(
          'journey-${tutorUnits.firstWhere((u) => u.pattern == "〜たことがある").id}',
        ),
      ),
    );
    expect(find.text('〜たことがある'), findsOneWidget);
    await press(find.text('N5'));
    await press(find.byKey(const ValueKey('journey-$taiId')));
    expect(find.text('Học tiếp'), findsOneWidget);
    await press(find.byKey(const ValueKey('journey-start')));
    expect(find.text('Bạn muốn ăn món gì ở đây?'), findsOneWidget);
    await back();
    final frog = find.byKey(const ValueKey('journey-frog'));
    final start = t.getCenter(frog);
    expect(start.dx, lessThan(180));
    final second = find.byKey(ValueKey('journey-${tutorUnits[1].id}'));
    await press(second);
    expect(t.getCenter(frog).dx, t.getCenter(second).dx);
    expect(t.getCenter(frog).dy, lessThan(start.dy));
    expect(find.text('Chặng 2'), findsOneWidget);
    expect(find.text('Xem 9 bài'), findsOneWidget);
    expect(find.text('Hoàn thành 0/5'), findsOneWidget);
    await press(find.byKey(const ValueKey('journey-details')));
    expect(find.text('Đã xong 0/9 bài'), findsOneWidget);
    expect(find.text('Luyện'), findsNWidgets(9));
    expect(find.text('Đặt câu'), findsNWidgets(9));
    await press(find.text('Đặt câu').at(1));
    expect(find.text('Đặt câu với 〜を'), findsOneWidget);
    await back();
    await press(find.text('Luyện cả chặng · 18 câu'));
    expect(
      t
          .widget<CuratedPracticeSessionScreen>(
            find.byType(CuratedPracticeSessionScreen),
          )
          .questions
          .length,
      18,
    );
    await back();
    await press(find.text('Luyện').at(1));
    final quiz = t
        .widget<CuratedPracticeSessionScreen>(
          find.byType(CuratedPracticeSessionScreen),
        )
        .questions;
    expect(quiz.length, 2);
    expect(quiz.first.grammarId.endsWith('0018'), isTrue);
    await back();
    await press(find.text('〜を'));
    expect(find.text('Chi tiết ngữ pháp'), findsOneWidget);
    await back();
    await back();
    await press(find.byKey(const ValueKey('journey-$taiId')));
    expect(t.getCenter(frog), start);
    expect(lessons.records.length, 1);
    expect(lessons.records[taiId]?.stage, TutorStage.cafe);
    for (final mood in [FrogMood.wink, FrogMood.joy, FrogMood.love]) {
      await press(frog);
      expect(t.widget<Frog>(find.byType(Frog)).mood, mood);
    }
    await press(find.byKey(const ValueKey('journey-start')));
    await t.enterText(find.byKey(const ValueKey('tutor-draft')), 'うどんを食べたいです。');
    await t.pumpAndSettle();
    await press(find.byKey(const ValueKey('tutor-submit')));
    expect(find.byType(MilestoneBurst), findsOneWidget);
    expect(find.text('Đậu'), findsOneWidget);
    expect(t.widget<Frog>(find.byType(Frog)).hat, Headwear.blossom);
    await press(find.text('Xong'));
    expect(find.text('Đã xong 1/9 bài'), findsOneWidget);
    expect(find.text('Học tiếp · 〜は〜です'), findsOneWidget);
    await press(find.byKey(const ValueKey('chapter-continue')));
    expect(find.text('Đặt câu với 〜は〜です'), findsOneWidget);
    for (final answer in ['私は学生です。', '明日は日曜日です。']) {
      await t.enterText(find.byKey(const ValueKey('tutor-draft')), answer);
      await t.pumpAndSettle();
      await press(find.byKey(const ValueKey('tutor-submit')));
    }
    await press(find.text('Xong'));
    expect(find.text('Đã xong 2/9 bài'), findsOneWidget);
    final chapters = await _chapters('N5');
    Future<void> solveRest(int i) async {
      for (final l in chapters[i].lessons.skip(1)) {
        for (final q in l.questions) {
          await bank.recordAttempt(_correct(q));
        }
      }
      await t.pumpAndSettle();
    }

    await solveRest(0);
    expect(find.text('Đã xong 9/9 bài'), findsOneWidget);
    await t.ensureVisible(find.text('Về bản đồ'));
    await t.pumpAndSettle();
    await t.tap(find.text('Về bản đồ'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 570));
    expect(find.byType(MilestoneBurst), findsOneWidget);
    expect(t.getCenter(frog).dx, inExclusiveRange(120, 240));
    await t.pumpAndSettle();
    expect(t.getCenter(frog).dx, greaterThan(240));
    expect(find.text('Hoàn thành 1/5'), findsOneWidget);
    expect(find.text('〜てもいい'), findsOneWidget);
    await press(find.byKey(const ValueKey('journey-start')));
    expect(find.text('Đặt câu với 〜てもいい'), findsOneWidget);
    for (final answer in ['写真を撮ってもいいですか', 'パソコンを使ってもいいですか']) {
      await t.enterText(find.byKey(const ValueKey('tutor-draft')), answer);
      await t.pumpAndSettle();
      await press(find.byKey(const ValueKey('tutor-submit')));
    }
    await press(find.text('Xong'));
    expect(find.text('Đã xong 1/9 bài'), findsOneWidget);
    await solveRest(1);
    await press(find.text('Về bản đồ'));
    expect(find.text('Hoàn thành 2/5'), findsOneWidget);
    expect(find.text('〜てはいけない'), findsOneWidget);
    expect(t.getCenter(frog).dx, lessThan(180));
    expect(t.getCenter(frog).dy, lessThan(start.dy));
    await press(second);
    expect(find.text('Luyện lại'), findsOneWidget);
    await press(find.byKey(const ValueKey('journey-start')));
    expect(find.text('Đặt câu với 〜てもいい'), findsOneWidget);
    await back();
    expect(find.text('Hoàn thành 2/5'), findsOneWidget);
    await back();
    await t.enterText(find.byKey(const ValueKey('grammar-search')), 'たい');
    await t.pumpAndSettle();
    await press(find.text('Về bài hôm nay'));
    expect(editor, findsOneWidget);
    expect(find.text('Hành trình của Đậu'), findsOneWidget);
    expect(find.text('Hoàn thành 2/5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
