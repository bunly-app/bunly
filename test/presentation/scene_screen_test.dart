import 'package:bunly/app/providers.dart';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/features/practice/domain/scene_session.dart';
import 'package:bunly/features/practice/domain/intent_coach.dart'
    show IntentCoach;
import 'package:bunly/features/practice/presentation/scene_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements SceneStore {
  LessonCheckpoint? point;
  int writes = 0;
  @override
  Future<LessonCheckpoint?> read() async => point;
  @override
  Future<void> save(LessonCheckpoint? value) async {
    writes++;
    point = value;
  }
}

class Bridge implements SceneBridge {
  bool offline = false;
  bool cancelled = false;
  String state = 'waiting';
  @override
  Future<String> publish(LessonCheckpoint point) async {
    if (offline) throw StateError('offline');
    return 'ticket';
  }

  @override
  Future<void> cancel(String code) async {
    cancelled = true;
  }

  @override
  Future<String> status(String code) async => state;
}

void main() {
  late MemoryStore store;
  late Bridge bridge;
  Future<void> open(
    WidgetTester t, {
    double scale = 1,
    bool dark = false,
    bool reduced = false,
    LessonCheckpoint? resume,
    IntentCoach? coach,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 740);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    store = MemoryStore()..point = resume;
    bridge = Bridge();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          if (coach != null) intentCoachProvider.overrideWithValue(coach),
          sceneStoreProvider.overrideWithValue(store),
          sceneBridgeProvider.overrideWithValue(bridge),
        ],
        child: MaterialApp(
          theme: bunlyTheme(dark ? Brightness.dark : Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 740),
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduced,
            ),
            child: SceneScreen(resume: resume),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label);
    await t.scrollUntilVisible(
      f,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('compare two actors, transfer meaning and preserve repair', (
    t,
  ) async {
    await open(t);
    await tap(t, '写真を撮ってください。');
    await tap(t, 'Ai sẽ chụp ảnh?');
    expect(find.text('Nhân viên chụp ảnh'), findsOneWidget);
    expect(find.text('Phân loại bằng mô hình trên máy'), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'もいいですか'));
    await t.pumpAndSettle();
    expect(find.text('Bạn chụp ảnh'), findsOneWidget);
    await t.tap(find.text('Thử trong lớp học'));
    await t.pumpAndSettle();
    expect(find.text('Bạn mở cửa sổ'), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'くれますか'));
    await t.pumpAndSettle();
    expect(find.text('Bạn cùng lớp mở cửa sổ'), findsOneWidget);
    await t.tap(find.text('Trở lại bài học'));
    await t.pumpAndSettle();
    expect(find.text('私が撮るんですか。'), findsOneWidget);
    expect(store.writes, 0);
    await tap(t, 'もいいですか');
    await tap(t, 'Ai sẽ chụp ảnh?');
    expect(find.text('Bạn chụp ảnh'), findsOneWidget);
    expect(store.writes, 1);
  });

  testWidgets('reopening a flash turn cannot erase help or a retry', (t) async {
    await open(t);
    await tap(t, SceneTurn.photo.sample);
    await tap(t, 'Tiếp tục trên điện thoại');
    await t.enterText(find.byType(TextField), 'フラッシュを使ってください。');
    await tap(t, 'Gửi câu');
    final retried = LessonCheckpoint.parse(store.point!.toJson());
    expect(retried.summary(hint: false, retried: false), contains('đã sửa'));
    await tap(t, 'Xem câu mẫu');
    final restored = LessonCheckpoint.parse(store.point!.toJson());
    await t.pumpWidget(const SizedBox());
    await open(t, resume: restored);
    await tap(t, 'Tiếp tục trên điện thoại');
    await t.enterText(find.byType(TextField), SceneTurn.flash.sample);
    await tap(t, 'Gửi câu');
    expect(find.textContaining('đã dùng gợi ý'), findsOneWidget);
    expect(store.point, isNull);
  });

  testWidgets(
    'large type, answer key fallback and no coaching for typed copies',
    (t) async {
      var calls = 0;
      await open(
        t,
        coach: IntentCoach((_, _) {
          calls++;
          return null;
        }),
        dark: true,
      );
      await tap(t, 'Tự gõ câu khác');
      await t.enterText(find.byType(TextField), SceneTurn.photo.sample);
      await tap(t, 'Gửi câu');
      expect(find.text('Ai sẽ chụp ảnh?'), findsNothing);
      expect(calls, 0);
      await t.pumpWidget(const SizedBox());
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, scale: 2, coach: IntentCoach((_, _) => null), dark: true);
      await tap(t, '写真を撮ってください。');
      await tap(t, 'Ai sẽ chụp ảnh?');
      expect(find.text('Đối chiếu với đáp án mẫu'), findsOneWidget);
      expect(find.text('Nhân viên chụp ảnh'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'free typing keeps draft, focuses errors and accepts a polite variant',
    (t) async {
      await open(t, dark: true, reduced: true);
      await tap(t, 'Tự gõ câu khác');
      final field = find.byType(TextField);
      await tap(t, 'Gửi câu');
      expect(
        find.text('Hãy nhập câu tiếng Nhật trước khi gửi.'),
        findsOneWidget,
      );
      expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(store.writes, 0);
      await t.enterText(field, '写真を撮ってください。');
      await t.pumpAndSettle();
      expect(find.text('Hãy nhập câu tiếng Nhật trước khi gửi.'), findsNothing);
      await tap(t, 'Gửi câu');
      expect(find.text('私が撮るんですか。'), findsOneWidget);
      await tap(t, 'Chọn câu có sẵn');
      await tap(t, 'Tự gõ câu khác');
      expect(find.text('Ai sẽ chụp ảnh?'), findsNothing);
      expect(t.widget<TextField>(field).controller!.text, '写真を撮ってください。');
      await t.enterText(field, '写真を撮ってもよろしいですか。');
      await t.pumpAndSettle();
      await tap(t, 'Gửi câu');
      expect(find.text('Bạn đã xin phép đúng'), findsOneWidget);
      expect(store.writes, 1);
      expect(store.point!.repaired, isTrue);
    },
  );

  testWidgets(
    'repair one phrase, cancel pending transfer, hint and retry stay outside scoring',
    (t) async {
      await open(t);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Tự gõ câu khác'), findsOneWidget);
      await tap(t, '写真を撮ってください。');
      expect(find.text('私が撮るんですか。'), findsOneWidget);
      expect(store.writes, 0);
      expect(find.text('何かご質問はありますか。'), findsNothing);
      await tap(t, 'もいいですか');
      expect(store.point!.repaired, isTrue);
      await tap(t, 'Học tiếp trên Web');
      expect(find.text('Web đã nhận bài'), findsNothing);
      await tap(t, 'Tiếp tục trên điện thoại');
      expect(bridge.cancelled, isTrue);
      await tap(t, 'Xem câu mẫu');
      await t.enterText(find.byType(TextField), SceneTurn.flash.sample);
      await tap(t, 'Gửi câu');
      expect(find.textContaining('Bạn đã dùng gợi ý'), findsOneWidget);
      expect(store.point, isNull);
      expect(store.writes, 3);
    },
  );
  testWidgets('Android offers an assisted route without a keyboard or USB', (
    t,
  ) async {
    await open(t);
    await tap(t, SceneTurn.photo.sample);
    expect(
      find.widgetWithText(FilledButton, 'Tiếp tục trên điện thoại'),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('Học tiếp trên Web'),
        matching: find.bySubtype<TextButton>(),
      ),
      findsOneWidget,
    );
    await tap(t, 'Tiếp tục trên điện thoại');
    await t.enterText(find.byType(TextField), 'フラッシュを');
    await tap(t, 'Ghép câu có gợi ý');
    expect(find.byType(TextField), findsNothing);
    await tap(t, 'フラッシュ');
    await tap(t, 'を');
    await tap(t, '使って');
    await tap(t, 'ください');
    await tap(t, 'Gửi câu');
    expect(find.text('私が使うんですか。'), findsOneWidget);
    await t.scrollUntilVisible(
      find.byTooltip('Bỏ cụm cuối'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Bỏ cụm cuối'));
    await t.pumpAndSettle();
    await tap(t, 'Quay lại tự gõ');
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'フラッシュを',
    );
    expect(find.text(SceneTurn.flash.sample), findsNothing);
    await tap(t, 'Ghép câu có gợi ý');
    await tap(t, 'もいいですか');
    await tap(t, 'Gửi câu');
    expect(find.textContaining('Bạn đã dùng gợi ý'), findsOneWidget);
    expect(store.point, isNull);
    expect(store.writes, 4);
  });

  testWidgets(
    'direct permission, submit twice, offline, expired, then confirmed',
    (t) async {
      await open(t);
      final ok = find.widgetWithText(OutlinedButton, SceneTurn.photo.sample);
      await t.tap(ok);
      await t.tap(ok);
      await t.pumpAndSettle();
      expect(store.writes, 1);
      expect(store.point!.repaired, isFalse);
      bridge.offline = true;
      await tap(t, 'Học tiếp trên Web');
      expect(find.textContaining('Chưa kết nối'), findsOneWidget);
      bridge.offline = false;
      await tap(t, 'Học tiếp trên Web');
      bridge.state = 'expired';
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.textContaining('Mã hết hạn'), findsOneWidget);
      expect(store.writes, 1);
      await tap(t, 'Học tiếp trên Web');
      bridge.state = 'received';
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('Web đã nhận bài'), findsOneWidget);
      expect(store.point, isNull);
    },
  );
  testWidgets(
    'resume in dark mode with large type and keep draft on wrong actor',
    (t) async {
      await open(
        t,
        scale: 2,
        dark: true,
        resume: LessonCheckpoint('a' * 32, repaired: true, hintUsed: false),
      );
      await tap(t, 'Tiếp tục trên điện thoại');
      await t.enterText(find.byType(TextField), 'フラッシュを使ってください。');
      await tap(t, 'Gửi câu');
      await t.scrollUntilVisible(
        find.byType(TextField),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'フラッシュを使ってください。',
      );
      expect(store.writes, 1);
      expect(store.point!.flashRetry, isTrue);
      expect(t.takeException(), isNull);
    },
  );
}
