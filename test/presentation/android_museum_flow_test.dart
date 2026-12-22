import 'dart:convert';
import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/grammar/data/grammar_mapper.dart';
import 'package:bunly/features/grammar/domain/grammar_catalog.dart';
import 'package:bunly/features/practice/data/local_practice_storage_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_practice_storage.dart';
import 'app_shell_test.dart' show closeLearning;
import 'personal_test.dart' show PersonalFake;
import 'scene_screen_test.dart' show MemoryStore;

void main() {
  testWidgets(
    'Android museum to two scored review questions without a Japanese keyboard or Web',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final data = (await t.runAsync(() async {
        Future<List<Map<String, dynamic>>> rows(String name) async =>
            (jsonDecode(await rootBundle.loadString('assets/data/$name.json'))
                    as List)
                .cast<Map<String, dynamic>>();
        final grammar = (await rows('grammar')).map(grammarFromJson);
        final questions = (await rows(
          'practice_questions',
        )).map(practiceQuestionFromJson);
        return (
          GrammarCatalog(grammar, origin: GrammarOrigin.source),
          questions.toList(),
        );
      }))!;
      final learning = PersonalFake();
      final practice = FakePracticeStorageRepository(initialQuestions: data.$2);
      final scene = MemoryStore();
      addTearDown(practice.dispose);
      addTearDown(() => closeLearning(learning));
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            catalogProvider.overrideWith((_) async => data.$1),
            learningRepositoryProvider.overrideWithValue(learning),
            practiceStorageRepositoryProvider.overrideWithValue(practice),
            sceneStoreProvider.overrideWithValue(scene),
            sceneBridgeProvider.overrideWithValue(null),
          ],
          child: const BunlyApp(),
        ),
      );
      await t.pumpAndSettle();
      Future<void> press(Finder target) async {
        if (target.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            target,
            120,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await press(find.byKey(const ValueKey('daily-start')));
      await press(find.text('写真を撮ってください。'));
      await press(find.text('もいいですか'));
      expect(scene.point!.repaired, isTrue);
      await t.pageBack();
      await t.pumpAndSettle();
      await press(find.text('Học tiếp · 1 câu'));
      expect(find.text('Học tiếp trên Web'), findsNothing);
      for (final text in [
        'Tiếp tục trên điện thoại',
        'Ghép câu có gợi ý',
        'フラッシュ',
        'を',
        '使って',
        'もいいですか',
        'Gửi câu',
      ]) {
        await press(find.text(text));
      }
      expect(find.textContaining('Bạn đã dùng gợi ý'), findsOneWidget);
      expect(scene.point, isNull);
      expect(practice.attempts, isEmpty);
      await press(find.text('Ôn 〜てもいい'));
      for (final answer in ['Tôi có thể chụp ảnh ở đây không?', '撮って']) {
        await press(find.text(answer));
        await press(find.byKey(const ValueKey('curated-submit-btn')));
        // A learner should not have to discover a second scroll after grading.
        final next = find.byKey(const ValueKey('curated-next-btn'));
        expect(next.hitTestable(), findsOneWidget);
        expect(t.getSize(next).height, greaterThanOrEqualTo(48));
        expect(t.getBottomRight(next).dy, lessThanOrEqualTo(740));
        expect(find.text('Chính xác').hitTestable(), findsOneWidget);
        await t.tap(next);
        await t.pumpAndSettle();
      }
      expect(find.text('Đúng 2/2 câu lần đầu'), findsOneWidget);
      expect(practice.attempts, hasLength(2));
      expect(
        practice.attempts.every((q) => q.isCorrect && q.isFirstIndependent),
        isTrue,
      );
      await press(find.text('Xong'));
      expect(find.text('Đã ôn 2 câu xin phép'), findsOneWidget);
      expect(find.textContaining('Ôn lại 〜てもいい vào'), findsOneWidget);
      expect(find.text('Luyện lại hội thoại'), findsOneWidget);
      await press(find.text('Tiến độ'));
      expect(find.text('100%'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
