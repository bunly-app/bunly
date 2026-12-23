import 'package:bunly/features/grammar/domain/sample_audio.dart';
import 'package:bunly/features/world/domain/world_choices.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/world/domain/ramen_visit.dart';
import 'package:bunly/features/world/domain/town_stop.dart';
import 'package:bunly/features/world/presentation/world_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements TutorStore {
  final data = <String, TutorCheckpoint>{};
  int writes = 0;
  bool fail = false;
  @override
  Future<Map<String, TutorCheckpoint>> readAll() async => Map.of(data);
  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    if (fail) throw StateError('offline disk');
    writes++;
    data[id] = point;
  }
}

class _Player implements SamplePlayer {
  final calls = <String>[];
  @override
  Future<bool> play(String clip) async {
    calls.add(clip);
    return true;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  test('All residents offer exactly one accepted sentence out of three', () {
    for (final stop in TownStop.values) {
      expect(stop.choices.toSet(), hasLength(3));
      expect(
        stop.choices.where(
          (line) => stop.unit.check(stop.stage, line) == TutorResult.correct,
        ),
        [stop.prompt.example],
        reason: stop.name,
      );
    }
  });
  testWidgets(
    'The journal can start a trail and open Hana without granting credit',
    (t) async {
      final store = _Store();
      final lesson = TutorLesson(store);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(lesson),
            worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
          ],
          child: const MaterialApp(home: WorldScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Sổ phố · 0/12'));
      await t.pumpAndSettle();
      final next = find.text('Gặp Hana · Nhà của Cốm');
      await t.ensureVisible(next);
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.text(TownStop.home.greeting), findsOneWidget);
      expect(store.writes, 0);
    },
  );
  testWidgets(
    'Aoi festival becomes available after independent transfer in Học',
    (t) async {
      final store = _Store();
      final lesson = TutorLesson(store);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(lesson),
            worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
          ],
          child: const MaterialApp(home: WorldScreen(start: TownStop.plaza)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Lễ hội hoa'), findsNothing);
      await lesson.advance(TutorStage.weekend, assisted: false);
      await lesson.advance(TutorStage.cafe, assisted: false);
      final container = ProviderScope.containerOf(
        t.element(find.byType(WorldScreen)),
      );
      container.invalidate(tutorProgressProvider);
      await t.pumpAndSettle();
      await t.tap(find.text('Lễ hội hoa'));
      await t.pumpAndSettle();
      expect(find.text(TownStop.festival.greeting), findsOneWidget);
      expect(store.writes, 2);
      await t.tap(find.byTooltip('Kết thúc trò chuyện'));
      await t.pumpAndSettle();
      expect(find.text('Gặp Ren'), findsOneWidget);
      expect(await lesson.resume(TownStop.festival.id), isNull);
    },
  );
  testWidgets(
    'Library buttons do not overlap at narrow widths or increased type sizes',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final lesson = TutorLesson(_Store());
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(lesson),
            worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
          ],
          child: const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.2)),
              child: WorldScreen(start: TownStop.library),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final invite = t.getRect(find.widgetWithText(ActionChip, 'Gặp Jun'));
      final action = t.getRect(
        find.byWidgetPredicate((w) => w is FilledButton),
      );
      expect(invite.bottom + 5, lessThanOrEqualTo(action.top));
      await t.tap(find.text('Gặp Jun'));
      await t.pumpAndSettle();
      expect(find.text('どの本ですか。'), findsOneWidget);
    },
  );
  testWidgets('Haru uses a separate skill and preserves the order checkpoint', (
    t,
  ) async {
    final store = _Store();
    final lesson = TutorLesson(store);
    await lesson.advance(TutorStage.weekend, assisted: false);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          tutorLessonProvider.overrideWithValue(lesson),
          worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
        ],
        child: const MaterialApp(home: WorldScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Gặp Haru'));
    await t.pumpAndSettle();
    expect(find.text('何を食べていますか。'), findsOneWidget);
    await t.tap(find.text(TownStop.haru.prompt.example));
    await t.pumpAndSettle();
    expect(find.text('おいしそうですね！'), findsOneWidget);
    expect(await lesson.resume(), TutorStage.cafe);
    expect(store.data.length, 2);
  });
  testWidgets(
    'A first order returns to the tutor without completing the lesson',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = _Store();
      final lesson = TutorLesson(store);
      String? resume;
      final player = _Player();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            listenToSampleProvider.overrideWithValue(ListenToSample(player)),
            tutorLessonProvider.overrideWithValue(lesson),
            worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    resume = await Navigator.of(context).push(
                      MaterialPageRoute<String>(
                        builder: (_) => const WorldScreen(),
                      ),
                    );
                  },
                  child: const Text('World'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('World'));
      await t.pumpAndSettle();
      await t.tap(find.text('Gọi món · 〜たい'));
      await t.pumpAndSettle();
      expect(player.calls, ['bunly_world_ramen_0']);
      expect(find.byType(TextField), findsNothing);
      for (final label in ['A', 'B', 'C']) {
        await t.tap(find.byTooltip('Nghe đáp án $label'));
        await t.pumpAndSettle();
      }
      expect(player.calls.skip(1).toSet(), {
        'bunly_world_ramen_1',
        'bunly_world_ramen_2',
        'bunly_world_ramen_3',
      });
      await t.tap(find.text(TownStop.ramen.choices.last));
      await t.pumpAndSettle();
      expect(find.textContaining('Chưa đúng ý'), findsOneWidget);
      expect(store.writes, 0);
      await t.tap(find.text(TownStop.ramen.prompt.example));
      await t.pumpAndSettle();
      expect(player.calls.last, 'bunly_world_ramen_4');
      expect(await lesson.resume(), TutorStage.station);
      await t.tap(find.text('Học tiếp với Cốm'));
      await t.pumpAndSettle();
      expect(resume, taiId);
      expect(store.writes, 1);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'A retry records one assisted choice without certifying mastery',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
      });
      t.view.physicalSize = const Size(320, 580);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = _Store();
      final lesson = TutorLesson(store);
      await lesson.advance(TutorStage.weekend, assisted: false);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(lesson),
            worldVisitProvider.overrideWithValue(RamenVisit(lesson)),
          ],
          child: const MaterialApp(home: WorldScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Gọi món · 〜たい'));
      await t.pumpAndSettle();
      final choice = find.text(TownStop.ramen.prompt.example);
      await t.ensureVisible(choice);
      store.fail = true;
      await t.tap(choice);
      await t.pumpAndSettle();
      expect(find.textContaining('Chưa lưu'), findsOneWidget);
      expect(choice, findsOneWidget);
      store.fail = false;
      await t.ensureVisible(choice);
      await t.tap(choice);
      await t.tap(choice);
      await t.pumpAndSettle();
      expect(store.writes, 2);
      expect(await lesson.resume(), TutorStage.station);
      expect(find.text('Học tiếp với Cốm'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
