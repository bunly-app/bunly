import 'dart:async';

import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/learning/presentation/profile_screen.dart';
import 'package:bunly/features/practice/domain/dialogue.dart';
import 'package:bunly/features/practice/presentation/dialogue_screen.dart';
import 'package:bunly/features/practice/presentation/ink_pad.dart';
import 'package:bunly/features/settings/domain/japanese_packs.dart';
import 'package:bunly/features/settings/presentation/japanese_packs_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_practice_storage.dart';
import 'app_test.dart' show SessionAuth, WidgetGrammar, WidgetLearning;

class _FakePackRepo implements JapanesePackRepository {
  _FakePackRepo({
    this.handwritingInstalled = false,
    this.speechInstalled = false,
  });

  bool handwritingInstalled;
  bool speechInstalled;
  int handwritingChecks = 0;
  int handwritingInstalls = 0;
  int speechChecks = 0;
  int speechInstalls = 0;

  Completer<bool>? handwritingGate;
  Completer<bool>? speechGate;
  JapanesePackProgressCallback? lastSpeechProgress;

  @override
  Future<bool> isHandwritingInstalled() async {
    handwritingChecks++;
    return handwritingInstalled;
  }

  @override
  Future<bool> installHandwriting() async {
    handwritingInstalls++;
    final ok = await (handwritingGate?.future ?? Future.value(true));
    if (ok) handwritingInstalled = true;
    return ok;
  }

  @override
  Future<bool> isSpeechInstalled() async {
    speechChecks++;
    return speechInstalled;
  }

  @override
  Future<bool> installSpeech({JapanesePackProgressCallback? onProgress}) async {
    speechInstalls++;
    lastSpeechProgress = onProgress;
    final ok = await (speechGate?.future ?? Future.value(true));
    if (ok) speechInstalled = true;
    return ok;
  }
}

class _MutableMic implements OfflineMicrophone {
  _MutableMic(this.repo);
  final _FakePackRepo repo;

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> installed(String locale) async =>
      locale == 'ja-JP' && repo.speechInstalled;

  @override
  Future<String?> listen(String locale) async => null;
}

Future<void> _pumpBunly(
  WidgetTester t,
  _FakePackRepo repo,
  SessionAuth auth,
  WidgetLearning personal,
  FakePracticeStorageRepository practice,
) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        grammarRepositoryProvider.overrideWithValue(WidgetGrammar()),
        learningRepositoryProvider.overrideWithValue(personal),
        practiceStorageRepositoryProvider.overrideWithValue(practice),
        japanesePackRepositoryProvider.overrideWithValue(repo),
        speakTurnProvider.overrideWithValue(SpeakTurn(_MutableMic(repo))),
      ],
      child: const BunlyApp(),
    ),
  );
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets(
    'Startup auto-installs missing packs, shows progress banner, then unlocks voice and hides banner',
    (t) async {
      final repo = _FakePackRepo()
        ..handwritingGate = Completer<bool>()
        ..speechGate = Completer<bool>();
      final auth = SessionAuth();
      final personal = WidgetLearning();
      final practice = FakePracticeStorageRepository();
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await personal.changes.close();
        await practice.dispose();
      });

      await _pumpBunly(t, repo, auth, personal, practice);

      final container = ProviderScope.containerOf(
        t.element(find.byType(BunlyApp)),
      );
      expect(repo.handwritingChecks, 1);
      expect(repo.handwritingInstalls, 1);
      expect(repo.speechChecks, 1);
      expect(repo.speechInstalls, 1);
      expect(
        find.byKey(const ValueKey('japanese-packs-banner')),
        findsOneWidget,
      );
      expect(find.text('Đang tự động cài gói tiếng Nhật'), findsOneWidget);

      repo.lastSpeechProgress?.call(0.42, 'downloading');
      await t.pump();
      expect(find.textContaining('42%'), findsOneWidget);

      repo.lastSpeechProgress?.call(null, 'installing');
      await t.pump();
      expect(find.textContaining('đang giải nén…'), findsOneWidget);

      repo.handwritingGate!.complete(true);
      repo.speechGate!.complete(true);
      await t.pumpAndSettle();

      expect(find.byKey(const ValueKey('japanese-packs-banner')), findsNothing);
      expect(container.read(japanesePacksControllerProvider).allReady, isTrue);
      expect(await container.read(tutorVoiceProvider.future), isTrue);

      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Already installed packs do not re-download and never show banner',
    (t) async {
      final repo = _FakePackRepo(
        handwritingInstalled: true,
        speechInstalled: true,
      );
      final auth = SessionAuth();
      final personal = WidgetLearning();
      final practice = FakePracticeStorageRepository();
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await personal.changes.close();
        await practice.dispose();
      });

      await _pumpBunly(t, repo, auth, personal, practice);
      await t.pumpAndSettle();

      expect(repo.handwritingChecks, 1);
      expect(repo.speechChecks, 1);
      expect(repo.handwritingInstalls, 0);
      expect(repo.speechInstalls, 0);
      expect(find.byKey(const ValueKey('japanese-packs-banner')), findsNothing);

      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'Concurrent ensureAll and ensurePack deduplicate repository installs',
    () async {
      final repo = _FakePackRepo()
        ..handwritingGate = Completer<bool>()
        ..speechGate = Completer<bool>();
      final controller = JapanesePacksController(EnsureJapanesePacks(repo));

      final f1 = controller.ensureAll();
      final f2 = controller.ensureAll();
      final f3 = controller.ensurePack(JapanesePackKind.handwriting);
      final f4 = controller.ensurePack(JapanesePackKind.speech);

      await Future<void>.delayed(Duration.zero);
      expect(repo.handwritingInstalls, 1);
      expect(repo.speechInstalls, 1);

      repo.handwritingGate!.complete(true);
      repo.speechGate!.complete(true);
      await Future.wait([f1, f2, f3, f4]);

      expect(controller.state.allReady, isTrue);
      expect(repo.handwritingInstalls, 1);
      expect(repo.speechInstalls, 1);
      controller.dispose();
    },
  );

  testWidgets(
    'Failure shows retry banner; dismissing hides banner while ProfileScreen keeps status and retry',
    (t) async {
      final repo = _FakePackRepo(handwritingInstalled: true)
        ..speechGate = Completer<bool>();
      final auth = SessionAuth();
      final personal = WidgetLearning();
      final practice = FakePracticeStorageRepository();
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await personal.changes.close();
        await practice.dispose();
      });

      await _pumpBunly(t, repo, auth, personal, practice);
      repo.speechGate!.complete(false);
      await t.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('japanese-packs-banner')),
        findsOneWidget,
      );
      expect(find.text('Chưa cài đủ gói tiếng Nhật'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('japanese-packs-retry')),
        findsOneWidget,
      );

      await t.tap(find.byTooltip('Ẩn thông báo'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('japanese-packs-banner')), findsNothing);

      await t.tap(find.byTooltip('Hồ sơ học tập'));
      await t.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('pack-status-handwriting')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey('pack-status-handwriting')),
        findsOneWidget,
      );
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('pack-status-speech')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('pack-status-speech')), findsOneWidget);

      final retryBtn = find.text('Cài đặt gói còn thiếu');
      await t.ensureVisible(retryBtn);
      await t.pumpAndSettle();

      repo.speechGate = Completer<bool>();
      await t.tap(retryBtn);
      await t.pump();
      expect(repo.handwritingInstalls, 0);
      expect(repo.speechInstalls, 2);

      repo.speechGate!.complete(true);
      await t.pumpAndSettle();
      expect(find.text('Cài đặt gói còn thiếu'), findsNothing);

      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'InkPad shows auto-install progress and unlocks canvas automatically when ready',
    (t) async {
      final repo = _FakePackRepo()..handwritingGate = Completer<bool>();
      final field = TextEditingController();
      addTearDown(field.dispose);

      await t.pumpWidget(
        ProviderScope(
          overrides: [japanesePackRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: Scaffold(
              body: InkPad(
                draft: InkDraft(),
                controller: field,
                onText: (_) {},
                onDone: () {},
              ),
            ),
          ),
        ),
      );
      await t.pump();
      await t.pump();

      expect(
        find.text('Đang tự động cài gói viết tay tiếng Nhật…'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ink-canvas')), findsNothing);

      repo.handwritingGate!.complete(true);
      await t.pumpAndSettle();

      expect(find.byKey(const ValueKey('ink-canvas')), findsOneWidget);
      expect(repo.handwritingInstalls, 1);
    },
  );

  testWidgets(
    'DialogueScreen enables Japanese mic automatically after speech pack installs',
    (t) async {
      final repo = _FakePackRepo(handwritingInstalled: true)
        ..speechGate = Completer<bool>();
      final mic = _MutableMic(repo);

      await t.pumpWidget(
        ProviderScope(
          overrides: [
            japanesePackRepositoryProvider.overrideWithValue(repo),
            speakTurnProvider.overrideWithValue(SpeakTurn(mic)),
          ],
          child: const MaterialApp(home: DialogueScreen()),
        ),
      );
      await t.pump();
      expect(find.text('Đáp tiếng Nhật'), findsNothing);

      final container = ProviderScope.containerOf(
        t.element(find.byType(DialogueScreen)),
      );
      final install = container
          .read(japanesePacksControllerProvider.notifier)
          .ensurePack(JapanesePackKind.speech);
      await t.pump();
      expect(
        find.textContaining('Đang tự động cài gói nhận giọng tiếng Nhật'),
        findsOneWidget,
      );

      repo.speechGate!.complete(true);
      await install;
      await t.pumpAndSettle();

      expect(find.text('Đáp tiếng Nhật'), findsOneWidget);
    },
  );
}
