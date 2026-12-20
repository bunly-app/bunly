import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/analysis/presentation/sentence_review_screen.dart';
import 'package:bunly/features/analysis/presentation/sentence_result_screen.dart';
import '../domain/sentence_preview_test.dart' show PreviewCatalog;
import 'personal_test.dart' show PersonalFake;
import 'app_shell_test.dart' show closeLearning;
import '../support/fake_practice_storage.dart'
    show FakePracticeStorageRepository;

void main() {
  for (final keyboard in [false, true]) {
    testWidgets('selecting a sample returns to the draft, keyboard $keyboard', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            grammarRepositoryProvider.overrideWithValue(PreviewCatalog()),
          ],
          child: const MaterialApp(home: SentenceReviewScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('sentence-input'));
      if (keyboard) {
        await tester.showKeyboard(field);
        tester.view.viewInsets = const FakeViewPadding(bottom: 245);
        await tester.pumpAndSettle();
      }
      final example = find.widgetWithText(ListTile, '日本へ行きたいです。');
      final page = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-review')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(example, 170, scrollable: page);
      await tester.pumpAndSettle();
      await tester.tap(example);
      await tester.pumpAndSettle();
      final input = tester.widget<TextField>(field);
      expect(input.controller!.text, '日本へ行きたいです。');
      if (!keyboard) expect(input.focusNode!.hasFocus, isFalse);
      expect(field.hitTestable(), findsOneWidget);
      expect(find.byType(SentenceResultScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty result returns to the originating Today or Search tab', (
    tester,
  ) async {
    final learning = PersonalFake();
    final practice = FakePracticeStorageRepository();
    addTearDown(practice.dispose);
    addTearDown(() => closeLearning(learning));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          grammarRepositoryProvider.overrideWithValue(PreviewCatalog()),
          learningRepositoryProvider.overrideWithValue(learning),
          practiceStorageRepositoryProvider.overrideWithValue(practice),
        ],
        child: const BunlyApp(),
      ),
    );
    await tester.pumpAndSettle();
    for (final search in [false, true]) {
      if (search) {
        await tester.tap(find.text('Tra cứu'));
        await tester.pumpAndSettle();
      }
      final tab = tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .selectedIndex;
      final open = search
          ? find.byTooltip('Quét / nhập câu tiếng Nhật')
          : find.text('Quét hoặc nhập câu');
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('sentence-input'));
      await tester.enterText(field, '別の文です。');
      await tester.pumpAndSettle();
      for (final edit in [true, false]) {
        await tester.tap(find.byKey(const ValueKey('sentence-primary-cta')));
        await tester.pumpAndSettle();
        final back = find.text('Về màn hình chính để tra cứu');
        await tester.scrollUntilVisible(
          back,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        if (edit) {
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(tester.widget<TextField>(field).controller!.text, '別の文です。');
          await tester.enterText(field, '別の文です。別の文。');
          await tester.pumpAndSettle();
        } else {
          await tester.tap(back);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<NavigationBar>(find.byType(NavigationBar))
                .selectedIndex,
            tab,
          );
        }
      }
    }
  });
  testWidgets(
    'confirm/edit demo sentence, detail preserves context, save creates one real note',
    (tester) async {
      Future<void> reveal(Finder finder, double delta) async {
        await tester.scrollUntilVisible(
          finder,
          delta,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
      }

      final learning = PersonalFake();
      final practiceStorage = FakePracticeStorageRepository();
      addTearDown(practiceStorage.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            grammarRepositoryProvider.overrideWithValue(PreviewCatalog()),
            learningRepositoryProvider.overrideWithValue(learning),
            practiceStorageRepositoryProvider.overrideWithValue(
              practiceStorage,
            ),
          ],
          child: const BunlyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tra cứu'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quét / nhập câu tiếng Nhật'));
      await tester.pumpAndSettle();
      expect(find.byType(SentenceReviewScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('sentence-input')),
        '日本へ行きたいです。',
      );
      Future<void> confirm() async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await reveal(find.text('Xác nhận và đối chiếu mẫu'), 250);
        await tester.tap(find.text('Xác nhận và đối chiếu mẫu'));
        await tester.pumpAndSettle();
      }

      await confirm();
      expect(find.byType(SentenceResultScreen), findsOneWidget);
      expect(find.text('Kết quả đối chiếu cục bộ'), findsOneWidget);
      expect(learning.notes, isEmpty);
      await reveal(find.text('Xem chi tiết mẫu và ví dụ'), 200);
      await tester.tap(find.text('Xem chi tiết mẫu và ví dụ'));
      await tester.pumpAndSettle();
      expect(find.text('Câu bạn đã xác nhận'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await reveal(find.text('Lưu câu làm ghi chú'), 200);
      await tester.tap(find.text('Lưu câu làm ghi chú'));
      await tester.pumpAndSettle();
      expect(learning.notes.single.content, '日本へ行きたいです。');
      expect(learning.notes.single.grammarId, 'g');
      await tester.tap(find.text('Đã lưu câu làm ghi chú trên thiết bị'));
      await tester.pumpAndSettle();
      expect(learning.notes.length, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await reveal(find.byKey(const ValueKey('sentence-input')), -250);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('sentence-input')))
            .controller!
            .text,
        '日本へ行きたいです。',
      );
      await tester.enterText(
        find.byKey(const ValueKey('sentence-input')),
        '別の文です。',
      );
      await confirm();
      expect(
        find.text('Chưa có ví dụ trùng trong kho hiện tại.'),
        findsOneWidget,
      );
      expect(find.text('Lưu câu làm ghi chú'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await closeLearning(learning);
    },
  );
}
