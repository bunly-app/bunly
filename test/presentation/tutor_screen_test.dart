import 'dart:async';
import 'package:flutter/services.dart';
import 'package:bunly/features/practice/presentation/ink_pad.dart';
import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/features/auth/domain/auth_repository.dart';
import 'app_test.dart' show SessionAuth, WidgetGrammar, WidgetLearning;
import '../support/fake_practice_storage.dart';
import 'package:bunly/features/practice/domain/dialogue.dart';
import 'package:bunly/features/practice/domain/tutor_units.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/presentation/tutor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Memory implements TutorStore {
  final progress = <String, TutorCheckpoint>{};
  TutorStage? get stage => progress[taiId]?.stage;
  @override
  Future<Map<String, TutorCheckpoint>> readAll() async => Map.of(progress);
  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    progress[id] = point;
  }
}

class _Sample implements OfflineMicrophone, SampleRecognizer {
  @override
  Future<void> cancel() async {}
  @override
  Future<bool> installed(String locale) async => true;
  @override
  Future<String?> listen(String locale) async =>
      throw StateError('Never open mic in sample mode');
  @override
  Future<String?> recognizeSample() async => '映画を見たいです';
}

class _Controlled extends _Sample implements TurnControl {
  final pending = Completer<String?>();
  int starts = 0, stops = 0, cancels = 0, releases = 0;
  @override
  Future<String?> listen(String locale) {
    starts++;
    return pending.future;
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }

  @override
  Future<void> stopTurn() async {
    stops++;
  }

  @override
  Future<void> releaseModel() async {
    releases++;
  }
}

class _DelayedStore extends _Memory {
  final wait = Completer<void>();
  int writes = 0;
  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    writes++;
    await wait.future;
    if (writes == 1) throw StateError('disk full');
    await super.save(id, point);
  }
}

class _PermissionMic extends _Controlled implements MicrophonePermission {
  _PermissionMic(this.access);
  MicrophoneAccess access;
  @override
  Future<MicrophoneAccess> checkJapanesePermission() async => access;
}

Future<void> _mountTurn(WidgetTester t, _Controlled mic) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        tutorLessonProvider.overrideWithValue(TutorLesson(_Memory())),
        speakTurnProvider.overrideWithValue(SpeakTurn(mic)),
      ],
      child: const MaterialApp(home: TutorScreen()),
    ),
  );
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField), '私は');
  await t.pumpAndSettle();
  await t.ensureVisible(find.text('Nói'));
  await t.tap(find.text('Nói'));
  await t.pumpAndSettle();
  expect(mic.starts, 0);
  await t.tap(find.text('Tiếp tục'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump();
}

void main() {
  testWidgets(
    'Continuous writing suggests above the pad, clears strokes and appends the next phrase',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const channel = MethodChannel('app.bunly.bunly/ink');
      final messenger = t.binding.defaultBinaryMessenger;
      int calls = 0;
      final prefixes = <String>[];
      final pending = Completer<List<String>>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'ready') return true;
        if (call.method == 'read') {
          prefixes.add(call.arguments['prefix'] as String);
          calls++;
          if (calls == 1) return pending.future;
          return [calls == 2 ? '週末' : '映画を見たいです', '週', '日'];
        }
        throw StateError(call.method);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final memory = _Memory();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
            tutorVoiceProvider.overrideWith((_) async => false),
          ],
          child: const MaterialApp(home: TutorScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Viết'));
      await t.pumpAndSettle();
      final pad = find.byKey(const ValueKey('ink-canvas'));
      final first = find.byKey(const ValueKey('ink-candidate-0'));
      Future<void> draw() async {
        await t.drag(pad, const Offset(0, 45));
        await t.pump();
      }

      await draw();
      await t.pump(const Duration(milliseconds: 500));
      expect(calls, 1);
      await draw();
      pending.complete(['古い']);
      await t.pump();
      expect(find.text('古い'), findsNothing);
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      expect(
        t.getBottomLeft(first).dy,
        lessThanOrEqualTo(t.getTopLeft(pad).dy),
      );
      expect(find.text('週末'), findsOneWidget);
      await t.tap(first);
      await t.pumpAndSettle();
      expect(pad, findsOneWidget);
      expect(t.widget<InkPad>(find.byType(InkPad)).draft.strokes, isEmpty);
      expect(first, findsNothing);
      expect(find.text('週末'), findsOneWidget);
      await draw();
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      await t.tap(first);
      await t.pumpAndSettle();
      expect(find.text('週末映画を見たいです'), findsOneWidget);
      expect(prefixes, ['', '', '週末']);
      expect(pad, findsOneWidget);
      expect(memory.progress, isEmpty);
      await t.tap(find.text('Viết xong'));
      await t.pumpAndSettle();
      expect(pad, findsNothing);
      expect(find.text('Trả lời'), findsOneWidget);
      expect(find.text('週末映画を見たいです'), findsOneWidget);
    },
  );

  testWidgets(
    'Switching accounts drops the draft and cancels a pending private turn',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final auth = SessionAuth();
      final personal = WidgetLearning();
      final practice = FakePracticeStorageRepository();
      final mic = _Controlled();
      final accounts = <String, _Memory>{};
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await personal.changes.close();
        await practice.dispose();
      });
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(WidgetGrammar()),
            learningRepositoryProvider.overrideWithValue(personal),
            practiceStorageRepositoryProvider.overrideWithValue(practice),
            speakTurnProvider.overrideWithValue(SpeakTurn(mic)),
            tutorLessonProvider.overrideWith((ref) {
              final account = ref.watch(userProvider).valueOrNull;
              return account == null
                  ? null
                  : TutorLesson(accounts.putIfAbsent(account.id, _Memory.new));
            }),
          ],
          child: const BunlyApp(),
        ),
      );
      await t.pumpAndSettle();
      Future<void> openTutor() async {
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        unawaited(
          nav.push(
            MaterialPageRoute<void>(builder: (_) => const TutorScreen()),
          ),
        );
        await t.pumpAndSettle();
      }

      await openTutor();
      await t.enterText(find.byKey(const ValueKey('tutor-draft')), '自分の文');
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Nói'));
      await t.tap(find.text('Nói'));
      await t.pumpAndSettle();
      await t.tap(find.text('Tiếp tục'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(mic.starts, 1);
      auth.user = const AppUser('B', '');
      auth.controller.add(auth.user);
      await t.pumpAndSettle();
      expect(find.byType(TutorScreen), findsNothing);
      expect(mic.cancels, 1);
      expect(mic.releases, 1);
      await openTutor();
      mic.pending.complete('古い');
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('tutor-draft')))
            .controller!
            .text,
        isEmpty,
      );
      expect(accounts.keys, containsAll(['A', 'B']));
      expect(accounts.values.every((m) => m.progress.isEmpty), isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final access in [
    MicrophoneAccess.denied,
    MicrophoneAccess.granted,
    MicrophoneAccess.unavailable,
  ]) {
    testWidgets('Permission response never initiates listening ($access)', (
      t,
    ) async {
      final mic = _PermissionMic(access);
      await _mountTurn(t, mic);
      expect(mic.starts, 0);
      expect(find.text('私は'), findsOneWidget);
      expect(
        find.textContaining(switch (access) {
          MicrophoneAccess.denied => 'chưa có quyền mic',
          MicrophoneAccess.granted => 'Đã cấp quyền',
          _ => 'Chưa kiểm tra được quyền mic',
        }),
        findsOneWidget,
      );
      mic.access = MicrophoneAccess.ready;
      await t.tap(find.text('Nói'));
      await t.pump();
      expect(mic.starts, 1);
      mic.pending.complete('勉強します');
      await t.pumpAndSettle();
      expect(find.text('私は勉強します'), findsOneWidget);
    });
  }
  testWidgets(
    'Background cancels once, resume cannot start mic or apply a late turn',
    (t) async {
      final mic = _Controlled();
      await _mountTurn(t, mic);
      expect(mic.starts, 1);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(state);
        await t.pump();
      }
      expect(mic.cancels, 1);
      expect(mic.starts, 1);
      mic.pending.complete('古い');
      await t.pumpAndSettle();
      expect(find.text('私は'), findsOneWidget);
      expect(find.text('Hủy nghe'), findsNothing);
    },
  );
  testWidgets('A stalled voice adapter can never overwrite a later edit', (
    t,
  ) async {
    final mic = _Controlled();
    await _mountTurn(t, mic);
    await t.pump(const Duration(seconds: 46));
    await t.pumpAndSettle();
    expect(mic.cancels, 1);
    await t.enterText(find.byType(TextField), '手入力');
    mic.pending.complete('古い');
    await t.pumpAndSettle();
    expect(find.text('手入力'), findsOneWidget);
  });

  testWidgets(
    'Double submit shares one write and a failed save keeps the draft for retry',
    (t) async {
      final memory = _DelayedStore();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
            tutorVoiceProvider.overrideWith((_) async => false),
          ],
          child: const MaterialApp(home: TutorScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '映画を見たいです');
      await t.pumpAndSettle();
      final send = find.byKey(const ValueKey('tutor-submit'));
      await t.ensureVisible(send);
      await t.tap(send);
      await t.tap(send);
      await t.pump();
      expect(memory.writes, 1);
      memory.wait.complete();
      await t.pumpAndSettle();
      expect(memory.progress, isEmpty);
      expect(find.text('映画を見たいです'), findsOneWidget);
      expect(find.textContaining('Chưa lưu được tiến độ'), findsOneWidget);
      await t.ensureVisible(send);
      await t.tap(send);
      await t.pumpAndSettle();
      expect(memory.stage, TutorStage.cafe);
      expect(memory.writes, 2);
    },
  );
  testWidgets(
    'All ten lessons at 200% on compact Android can open and return',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final u in tutorUnits) {
        await t.pumpWidget(
          ProviderScope(
            key: ValueKey(u.id),
            overrides: [
              tutorLessonProvider.overrideWithValue(TutorLesson(_Memory())),
              tutorVoiceProvider.overrideWith((_) async => true),
            ],
            child: MaterialApp(
              theme: ThemeData.dark(),
              builder: (_, child) => MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(child: TutorIntro(unit: u)),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final start = find.byKey(const ValueKey('tutor-start'));
        await t.ensureVisible(start);
        await t.tap(start);
        await t.pumpAndSettle();
        expect(find.byType(TutorScreen), findsOneWidget);
        expect(t.takeException(), isNull, reason: u.pattern);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(start, findsOneWidget);
      }
    },
  );

  for (final abort in [false, true]) {
    testWidgets(
      'Confirm speech before capture, protect draft on late results (cancel=$abort)',
      (t) async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final mic = _Controlled();
        final memory = _Memory();
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
              speakTurnProvider.overrideWithValue(SpeakTurn(mic)),
            ],
            child: const MaterialApp(home: TutorScreen()),
          ),
        );
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '私は');
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Nói'));
        await t.tap(find.text('Nói'));
        await t.pumpAndSettle();
        expect(mic.starts, 0);
        await t.tap(find.text('Tiếp tục'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.pump();
        expect(mic.starts, 1);
        final button = find.text(abort ? 'Hủy nghe' : 'Nói xong');
        await t.ensureVisible(button);
        await t.pump();
        await t.tap(button);
        await t.pump();
        expect(mic.cancels, abort ? 1 : 0);
        expect(mic.stops, abort ? 0 : 1);
        mic.pending.complete('映画 を 見たい です');
        await t.pumpAndSettle();
        expect(
          t.widget<TextField>(find.byType(TextField)).controller!.text,
          abort ? '私は' : '私は映画を見たいです',
        );
        expect(memory.progress, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
        expect(mic.releases, 1);
      },
    );
  }

  testWidgets(
    'Sample mode preserves a draft, does not open mic or grant mastery',
    (t) async {
      final memory = _Memory();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
            samplePackProvider.overrideWithValue(true),
            speakTurnProvider.overrideWithValue(SpeakTurn(_Sample())),
          ],
          child: const MaterialApp(home: TutorScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '書きかけ');
      await t.tap(find.byTooltip('Thử giọng mẫu'));
      await t.pumpAndSettle();
      expect(find.text('Khớp câu mẫu'), findsOneWidget);
      await t.tap(find.text('Quay lại bài'));
      await t.pumpAndSettle();
      expect(find.text('書きかけ'), findsOneWidget);
      expect(memory.progress, isEmpty);
    },
  );
  testWidgets(
    'A second lesson has independent art, correction and transfer at large font',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final unit = tutorUnits[1];
      final memory = _Memory();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
            tutorVoiceProvider.overrideWith((_) async => false),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 740),
                textScaler: TextScaler.linear(1.4),
              ),
              child: TutorScreen(id: unit.id),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final prompt in unit.prompts.take(2)) {
        expect(t.widget<TutorArt>(find.byType(TutorArt)).place, prompt.place);
        await t.enterText(find.byType(TextField), prompt.answers.last);
        await t.pumpAndSettle();
        final submit = find.byKey(const ValueKey('tutor-submit'));
        await t.ensureVisible(submit);
        await t.pumpAndSettle();
        await t.tap(submit);
        await t.pumpAndSettle();
      }
      expect(memory.progress[unit.id]?.stage, TutorStage.complete);
      expect(memory.stage, isNull);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Guided correction, hint and independent transfer on small Android screen',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final memory = _Memory();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            tutorLessonProvider.overrideWithValue(TutorLesson(memory)),
            tutorVoiceProvider.overrideWith((_) async => false),
          ],
          child: const MaterialApp(home: TutorScreen()),
        ),
      );
      await t.pumpAndSettle();
      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> answer(String text) async {
        await t.enterText(find.byType(TextField), text);
        await t.pumpAndSettle();
        await press(find.byKey(const ValueKey('tutor-submit')));
      }

      await answer('映画を見ますたいです。');
      expect(find.textContaining('Bỏ ます'), findsOneWidget);
      await answer('映画を見たいです。');
      expect(memory.stage, TutorStage.cafe);
      await answer('映画を見たいです。');
      expect(memory.stage, TutorStage.cafe);
      await press(find.text('Xem câu mẫu'));
      await answer('うどんが食べたいです。');
      expect(memory.stage, TutorStage.station);
      await answer('京都に行きたいです。');
      expect(memory.stage, TutorStage.complete);
      expect(find.text('Xong'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
