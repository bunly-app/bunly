import 'dart:async';
import 'dart:typed_data';
import 'package:bunly/features/ocr/presentation/region_screen.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/presentation/tutor_screen.dart';
import 'package:bunly/features/grammar/data/grammar_mapper.dart';
import 'dart:convert';
import 'dart:io';

import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/app/config.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/features/analysis/domain/grammar_analysis.dart';
import 'package:bunly/features/analysis/presentation/sentence_result_screen.dart';
import 'package:bunly/features/analysis/presentation/sentence_review_screen.dart';
import 'package:bunly/features/auth/domain/auth_repository.dart';
import 'package:bunly/features/grammar/domain/grammar_catalog.dart';
import 'package:bunly/features/grammar/domain/grammar_point.dart';
import 'package:bunly/features/grammar/domain/grammar_repository.dart';
import 'package:bunly/features/ocr/domain/ocr_draft.dart';
import 'package:bunly/features/practice/domain/practice_engine.dart';
import 'package:bunly/features/practice/domain/practice_storage.dart';
import 'package:bunly/features/practice/presentation/practice_history_screen.dart';
import 'package:bunly/features/practice/presentation/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_practice_storage.dart';
import 'app_shell_test.dart' show closeLearning;
import 'app_test.dart' show SessionAuth;
import 'personal_test.dart' show PersonalFake;

class _CuratedCatalog implements GrammarRepository {
  @override
  Future<GrammarCatalog> load() async => GrammarCatalog(const [
    GrammarPoint(
      id: 'g1',
      pattern: '〜たことがある',
      level: 'N4',
      category: 'experience',
      meaning: 'Đã từng làm gì đó',
      formula: 'V(た) + ことがある',
      usage: 'Kinh nghiệm trong quá khứ',
      examples: [GrammarExample('日本へ行ったことがある。', 'Tôi đã từng đi Nhật.')],
    ),
    GrammarPoint(
      id: 'g2',
      pattern: '〜たい',
      level: 'N5',
      category: 'desire',
      meaning: 'Muốn làm gì đó',
      formula: 'V(ます) + たい',
      usage: 'Mong muốn bản thân',
      examples: [GrammarExample('日本へ行きたいです。', 'Tôi muốn đi Nhật.')],
    ),
  ], origin: GrammarOrigin.source);
}

List<CuratedPracticeQuestion> _curatedBank() => [
  CuratedPracticeQuestion(
    id: 'q1',
    grammarId: 'g1',
    contentVersion: 1,
    type: PracticeBankType.mcq,
    prompt: '日本へ（　？　）ことがあります。',
    options: const ['行く', '行った', '行きます', '行かない'],
    correctOptionIndex: 1,
    explanationVi: 'Phải chia quá khứ thể た trước ことがある.',
  ),
  CuratedPracticeQuestion(
    id: 'q2',
    grammarId: 'g1',
    contentVersion: 1,
    type: PracticeBankType.cloze,
    prompt: '納豆を［　　　］ことがありません。',
    acceptedAnswers: const ['食べた', 'たべた'],
    explanationVi: 'Dạng phủ định vẫn dùng V(た) + ことがありません.',
  ),
  CuratedPracticeQuestion(
    id: 'q3',
    grammarId: 'g2',
    contentVersion: 1,
    type: PracticeBankType.mcq,
    prompt: '日本へ（　？　）たいです。',
    options: const ['行き', '行く', '行った', '行かない'],
    correctOptionIndex: 0,
    explanationVi: 'Bỏ ます rồi cộng たい.',
  ),
];

Future<void> _reveal(
  WidgetTester tester,
  Finder target, {
  required Finder scrollable,
  double delta = 150,
}) async {
  await tester.scrollUntilVisible(target, delta, scrollable: scrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _revealAndTap(
  WidgetTester tester,
  Finder target, {
  required Finder scrollable,
  double delta = 150,
}) async {
  await _reveal(tester, target, scrollable: scrollable, delta: delta);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

class _FullCatalog implements GrammarRepository {
  @override
  Future<GrammarCatalog> load() async => GrammarCatalog(
    (jsonDecode(File('assets/data/grammar.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>()
        .map(grammarFromJson)
        .toList(),
    origin: GrammarOrigin.source,
  );
}

class _EmptyCheckpoint implements TutorStore {
  @override
  Future<Map<String, TutorCheckpoint>> readAll() async => {};
  @override
  Future<void> save(String id, TutorCheckpoint point) async =>
      fail('Opening a lesson cannot advance it');
}

class _RepairableOcr extends FakeOcrRepository implements RegionOcrRepository {
  final image = File('assets/ocr/real0.jpg').readAsBytesSync();
  @override
  Future<OcrDraft?> scanRegion(OcrSource source, SelectRegion select) async {
    await select(image);
    return scan(source);
  }

  @override
  Future<OcrDraft?> scanBytes(Uint8List png) async => fail('Unexpected rescan');
}

class _CameraRegionOcr extends FakeOcrRepository
    implements RegionOcrRepository {
  final image = File('assets/ocr/real0.jpg').readAsBytesSync();
  int scanBytesCalls = 0;
  Uint8List? lastBytes;

  @override
  Future<OcrDraft?> scanRegion(OcrSource source, SelectRegion select) async {
    sourceCalls.add(source);
    final selected = await select(image);
    if (selected == null) return null;
    return scanBytes(selected);
  }

  @override
  Future<OcrDraft?> scanBytes(Uint8List png) async {
    scanBytesCalls++;
    lastBytes = png;
    return nextDraft ?? OcrDraft(draftId: 'cam-region', text: '東京駅');
  }
}

void main() {
  testWidgets(
    'Camera capture opens RegionScreen like sample flow before running OCR',
    (tester) async {
      final auth = SessionAuth()..user = const AppUser('mock', '');
      final ocr = _CameraRegionOcr()
        ..nextDraft = OcrDraft(draftId: 'cam-1', text: '東京駅');
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configProvider.overrideWithValue(const AppConfig()),
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(_FullCatalog()),
            ocrRepositoryProvider.overrideWithValue(ocr),
          ],
          child: const MaterialApp(home: SentenceReviewScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final list = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-review')),
            matching: find.byType(Scrollable),
          )
          .first;
      final cameraBtn = find.byKey(const ValueKey('ocr-camera-button'));
      final input = find.byKey(const ValueKey('sentence-input'));

      // Codec and PNG work run outside the widget test's fake clock.
      Future<void> waitForImage({bool scanning = false}) async {
        final image = find.descendant(
          of: find.byType(RegionScreen),
          matching: find.byType(RawImage),
        );
        bool ready() =>
            scanning ? ocr.scanBytesCalls > 0 : image.evaluate().isNotEmpty;
        for (var attempt = 0; attempt < 200 && !ready(); attempt++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(
          ready(),
          isTrue,
          reason: scanning
              ? 'PNG did not reach OCR'
              : 'Region image did not decode',
        );
        await tester.pumpAndSettle();
      }

      // 1) Tap Camera -> pushes RegionScreen without invoking OCR immediately.
      await _reveal(tester, cameraBtn, scrollable: list);
      await tester.tap(cameraBtn);
      await tester.pump();
      await waitForImage();

      final regionFinder = find.byType(RegionScreen);
      expect(regionFinder, findsOneWidget);
      final region = tester.widget<RegionScreen>(regionFinder);
      expect(region.glyphOnly, isFalse);
      expect(region.scan, isNotNull);
      expect(region.readGlyph, isNotNull);
      expect(region.onGlyph, isNotNull);
      expect(find.text('Tìm dòng tiếng Nhật'), findsOneWidget);
      expect(find.text('Đọc vùng đã chọn'), findsOneWidget);
      expect(ocr.scanBytesCalls, 0);

      // 2) Cancel RegionScreen -> OCR is never invoked, input stays empty.
      Navigator.of(tester.element(regionFinder)).pop();
      await tester.pumpAndSettle();
      expect(ocr.scanBytesCalls, 0);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);

      // 3) Tap Camera again and confirm region -> OCR runs once with PNG bytes.
      await _reveal(tester, cameraBtn, scrollable: list);
      await tester.tap(cameraBtn);
      await tester.pump();
      await waitForImage();

      final acceptBtn = find.text('Đọc vùng đã chọn');
      await tester.ensureVisible(acceptBtn);
      await tester.pumpAndSettle();
      await tester.tap(acceptBtn);
      await tester.pump();
      await waitForImage(scanning: true);

      expect(ocr.sourceCalls, [OcrSource.camera, OcrSource.camera]);
      expect(ocr.scanBytesCalls, 1);
      expect(ocr.lastBytes, isNotNull);
      expect(ocr.lastBytes, isNotEmpty);
      expect(tester.widget<TextField>(input).controller!.text, '東京駅');
      await _reveal(
        tester,
        find.byKey(const ValueKey('ocr-repair')),
        scrollable: list,
      );
      expect(find.byKey(const ValueKey('ocr-repair')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Repair replaces the selected glyph, reusing the original image once',
    (tester) async {
      final auth = SessionAuth()..user = const AppUser('mock', '');
      final ocr = _RepairableOcr()
        ..nextDraft = OcrDraft(draftId: 'repair', text: '映画を見たぃです。');
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configProvider.overrideWithValue(const AppConfig()),
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(_FullCatalog()),
            ocrRepositoryProvider.overrideWithValue(ocr),
          ],
          child: MaterialApp(home: const SentenceReviewScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-review')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('ocr-gallery-button')),
        scrollable: list,
      );
      final input = find.byKey(const ValueKey('sentence-input'));
      final controller = tester
          .widget<EditableText>(
            find.descendant(of: input, matching: find.byType(EditableText)),
          )
          .controller;
      expect(controller.text, '映画を見たぃです。');
      controller.selection = const TextSelection(
        baseOffset: 5,
        extentOffset: 6,
      );
      final repair = find.byKey(const ValueKey('ocr-repair'));
      await _reveal(tester, repair, scrollable: list);
      await tester.tap(repair);
      // The native image decoder runs outside the widget test clock.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      final screen = find.byType(RegionScreen);
      final region = tester.widget<RegionScreen>(screen);
      expect(region.bytes, same(ocr.image));
      expect(region.glyphOnly, isTrue);
      region.onGlyph!('い');
      Navigator.of(tester.element(screen)).pop();
      await tester.pumpAndSettle();
      expect(controller.text, '映画を見たいです。');
      expect(ocr.sourceCalls, [OcrSource.gallery]);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final edited in ['映画を見たいです。', '東京駅', '映画を見たいです。写真を撮ってもいいですか。']) {
    testWidgets(
      'Edited OCR maps locally without copying the answer ($edited)',
      (tester) async {
        final auth = SessionAuth()..user = const AppUser('mock', '');
        final learning = PersonalFake();
        final practice = FakePracticeStorageRepository();
        final ocr = FakeOcrRepository(
          nextDraft: OcrDraft(
            draftId: 'fixture',
            text: '映画を見たぃです。',
            rawText: '映画を見たぃです。',
            lines: const [OcrLine(text: '映画を見たぃです。', confidence: .65)],
            averageConfidence: .65,
            minConfidence: .65,
            latencyMs: 2,
          ),
        );
        addTearDown(() async {
          await auth.controller.close();
          await auth.recoveryController.close();
          await closeLearning(learning);
          await practice.dispose();
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              configProvider.overrideWithValue(const AppConfig()),
              authRepositoryProvider.overrideWithValue(auth),
              grammarRepositoryProvider.overrideWithValue(_FullCatalog()),
              learningRepositoryProvider.overrideWithValue(learning),
              practiceStorageRepositoryProvider.overrideWithValue(practice),
              ocrRepositoryProvider.overrideWithValue(ocr),
              tutorLessonProvider.overrideWithValue(
                TutorLesson(_EmptyCheckpoint()),
              ),
              tutorVoiceProvider.overrideWith((_) async => false),
            ],
            child: MaterialApp(
              theme: bunlyTheme(Brightness.light),
              home: const SentenceReviewScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder scroll(String key) => find
            .descendant(
              of: find.byKey(PageStorageKey(key)),
              matching: find.byType(Scrollable),
            )
            .first;
        await _revealAndTap(
          tester,
          find.byKey(const ValueKey('ocr-gallery-button')),
          scrollable: scroll('sentence-review'),
        );
        await tester.enterText(
          find.byKey(const ValueKey('sentence-input')),
          edited,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sentence-primary-cta')));
        await tester.pumpAndSettle();
        final screen = tester.widget<SentenceResultScreen>(
          find.byType(SentenceResultScreen),
        );
        final matches = screen.result!.matches;
        if (edited == '東京駅') {
          expect(matches, isEmpty);
          await _reveal(
            tester,
            find.text('Tìm thủ công trong Kho ngữ pháp'),
            scrollable: scroll('sentence-result'),
            delta: 160,
          );
          expect(find.byType(TutorIntro), findsNothing);
          await tester.pumpWidget(const SizedBox());
          return;
        }
        if (edited == '映画を見たいです。') {
          expect(matches.single.id, taiId);
        }
        if (edited.contains('写真')) {
          expect(matches.map((p) => p.pattern), containsAll(['〜たい', '〜てもいい']));
        }
        await _revealAndTap(
          tester,
          find.text('Xem chi tiết mẫu và ví dụ').first,
          scrollable: scroll('sentence-result'),
        );
        expect(
          tester.widget<TutorIntro>(find.byType(TutorIntro)).unit.id,
          matches.first.id,
        );
        final start = find.byKey(const ValueKey('tutor-start'));
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TutorScreen>(find.byType(TutorScreen)).id,
          matches.first.id,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('tutor-draft')))
              .controller!
              .text,
          isEmpty,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Review actions stay tappable at 200% after mistakes and skips', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.padding = const FakeViewPadding(bottom: 32);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final bank = _curatedBank();
    final storage = FakePracticeStorageRepository(initialQuestions: bank);
    final container = ProviderContainer(
      overrides: [practiceStorageRepositoryProvider.overrideWithValue(storage)],
    );
    addTearDown(storage.dispose);
    addTearDown(container.dispose);
    await container.read(userProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: bunlyTheme(Brightness.dark),
          home: CuratedPracticeSessionScreen(
            questions: bank.take(2).toList(),
            pool: bank,
            catalogById: const {},
            source: PracticeSessionSource.custom,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = find.byType(Scrollable).first;
    final retry = find.byKey(const ValueKey('curated-retry-btn'));
    final next = find.byKey(const ValueKey('curated-next-btn'));
    void expectVisible(Finder button) {
      expect(button.hitTestable(), findsOneWidget);
      final rect = tester.getRect(button);
      expect(rect.height, greaterThanOrEqualTo(48));
      expect(rect.bottom, lessThanOrEqualTo(608));
      expect(rect.top, greaterThan(56));
    }

    await _revealAndTap(tester, find.text('行く'), scrollable: scroll);
    await _revealAndTap(
      tester,
      find.text('Kiểm tra đáp án'),
      scrollable: scroll,
    );
    expectVisible(retry);
    expectVisible(next);
    final position = tester.getRect(next);
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(tester.getRect(next), position);
    expect(find.text('Bạn trả lời “行く”'), findsOneWidget);
    expect(find.text('Đáp án đúng là 行った'), findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(next, findsNothing);
    await _revealAndTap(tester, find.text('行った'), scrollable: scroll);
    await _revealAndTap(
      tester,
      find.text('Kiểm tra đáp án'),
      scrollable: scroll,
    );
    expectVisible(next);
    expect(retry, findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    await _revealAndTap(tester, find.text('Bỏ qua'), scrollable: scroll);
    expectVisible(next);
    expectVisible(retry);
    expect(find.text('Xem tổng kết'), findsOneWidget);
    expect(storage.attempts, hasLength(3));
    expect(storage.attempts[1].isFirstIndependent, isFalse);
    expect(storage.attempts.last.isSkipped, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'OCR empty warning, editable draft, timeout/processing retry with identical request_id, live AI highlight and save note',
    (tester) async {
      final auth = SessionAuth()..user = const AppUser('u1', 'u1@bunly.edu.vn');
      final learning = PersonalFake();
      final ocr = FakeOcrRepository(
        errorToThrow: const OcrException(
          OcrFailureKind.emptyText,
          'Không nhận diện được chữ tiếng Nhật trong ảnh.',
        ),
      );
      var callCount = 0;
      final analysisRepo = FakeGrammarAnalysisRepository(
        onAnalyze: (reqId, text) async {
          callCount++;
          if (callCount == 1) {
            throw AnalysisException(
              AnalysisFailureKind.processing,
              requestId: reqId,
              retryAfterMs: 500,
              retryable: true,
              message: 'Đang xử lý.',
            );
          }
          if (callCount == 2) {
            throw AnalysisException(
              AnalysisFailureKind.timeout,
              requestId: reqId,
              retryable: true,
              message: 'Hết thời gian chờ (30s). Hãy thử lại.',
            );
          }
          return GrammarAnalysisResult(
            requestId: reqId,
            text: text,
            matches: const [
              GrammarAnalysisMatch(
                grammarId: 'g1',
                span: AnalysisUtf16Span(
                  startUtf16: 3,
                  endUtf16: 11,
                  text: '行ったことがある',
                ),
              ),
            ],
            remainingQuota: 18,
            isLiveAi: true,
          );
        },
      );
      final practiceStorage = FakePracticeStorageRepository();
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await closeLearning(learning);
        await practiceStorage.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configProvider.overrideWithValue(
              const AppConfig(
                connected: true,
                supabaseUrl: 'https://example.supabase.co',
                supabaseAnonKey: 'anon-key',
              ),
            ),
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(_CuratedCatalog()),
            learningRepositoryProvider.overrideWithValue(learning),
            practiceStorageRepositoryProvider.overrideWithValue(
              practiceStorage,
            ),
            ocrRepositoryProvider.overrideWithValue(ocr),
            grammarAnalysisRepositoryProvider.overrideWithValue(analysisRepo),
            learningSyncProvider.overrideWithValue(null),
            pendingSyncProvider.overrideWith((ref) => Stream.value(0)),
          ],
          child: MaterialApp(
            theme: bunlyTheme(Brightness.light),
            home: const SentenceReviewScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Quota banner loaded cleanly.
      expect(find.textContaining('còn 19/20 lượt'), findsOneWidget);

      final reviewScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-review')),
            matching: find.byType(Scrollable),
          )
          .first;

      // 1) Camera OCR fails with emptyText -> non-blocking warning, AI not invoked.
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('ocr-camera-button')),
        scrollable: reviewScroll,
      );
      await _reveal(
        tester,
        find.text('Không nhận diện được chữ tiếng Nhật trong ảnh.'),
        scrollable: reviewScroll,
      );
      expect(
        find.text('Không nhận diện được chữ tiếng Nhật trong ảnh.'),
        findsOneWidget,
      );
      expect(analysisRepo.submittedRequests, isEmpty);

      // 2) Gallery OCR succeeds -> fills editable draft, still never auto-calls AI.
      ocr.errorToThrow = null;
      ocr.nextDraft = OcrDraft(draftId: 'ocr-1', text: '  日本へ行ったことがある。\r\n');
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('ocr-gallery-button')),
        scrollable: reviewScroll,
        delta: -150,
      );
      await _reveal(
        tester,
        find.byKey(const ValueKey('ocr-review-summary')),
        scrollable: reviewScroll,
        delta: -150,
      );
      expect(find.byKey(const ValueKey('ocr-review-summary')), findsOneWidget);
      expect(find.textContaining('Đã đọc chữ từ ảnh'), findsOneWidget);
      await _reveal(
        tester,
        find.byKey(const ValueKey('sentence-input')),
        scrollable: reviewScroll,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('sentence-input')))
            .controller!
            .text,
        '日本へ行ったことがある。',
      );
      expect(analysisRepo.submittedRequests, isEmpty);

      // 3) Tap AI CTA -> auto-retries 202 processing once with SAME request_id, then surfaces timeout preserving draft.
      await tester.tap(find.byKey(const ValueKey('sentence-primary-cta')));
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(analysisRepo.submittedRequests.length, 2);
      expect(
        analysisRepo.submittedRequests[0].requestId,
        analysisRepo.submittedRequests[1].requestId,
      );
      expect(
        find.text('Hết thời gian chờ (30s). Hãy thử lại.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('sentence-input')))
            .controller!
            .text,
        '日本へ行ったことがある。',
      );

      // 4) Manual retry WITHOUT editing reuses EXACT same request_id and opens SentenceResultScreen!
      await tester.tap(find.byKey(const ValueKey('sentence-primary-cta')));
      await tester.pumpAndSettle();

      expect(analysisRepo.submittedRequests.length, 3);
      expect(
        analysisRepo.submittedRequests[2].requestId,
        analysisRepo.submittedRequests[0].requestId,
      );
      expect(find.byType(SentenceResultScreen), findsOneWidget);
      expect(find.text('Phân tích AI · Còn 18 lượt'), findsOneWidget);

      final resultScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-result')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _reveal(
        tester,
        find.text('Trong câu: 「行ったことがある」'),
        scrollable: resultScroll,
        delta: 180,
      );
      expect(find.text('N4'), findsOneWidget);
      expect(find.text('〜たことがある'), findsOneWidget);
      expect(find.text('Trong câu: 「行ったことがある」'), findsOneWidget);
      expect(find.textContaining('Hybrid AI'), findsNothing);
      expect(find.textContaining('Gemini Cloud'), findsNothing);
      expect(find.textContaining('ms'), findsNothing);

      // 5) Bookmark pattern & save note from SentenceResultScreen.
      await _revealAndTap(
        tester,
        find.text('Lưu mẫu'),
        scrollable: resultScroll,
        delta: 180,
      );
      expect(learning.summary.saved, contains('g1'));

      await _revealAndTap(
        tester,
        find.text('Lưu câu làm ghi chú'),
        scrollable: resultScroll,
        delta: 180,
      );
      expect(learning.notes.single.grammarId, 'g1');
      expect(learning.notes.single.content, '日本へ行ったことがある。');

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'curated practice, SRS due card on TodayScreen, real accuracy & weak mistake in Progress and PracticeHistoryScreen',
    (tester) async {
      final auth = SessionAuth()..user = const AppUser('u1', 'u1@bunly.edu.vn');
      final learning = PersonalFake();
      final practiceStorage = FakePracticeStorageRepository(
        initialQuestions: _curatedBank(),
        initialReviewStates: [
          ReviewStateEntry(
            grammarId: 'g1',
            stage: 0,
            dueAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
            isTentative: true,
            updatedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          ),
        ],
        isTentative: true,
      );
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await closeLearning(learning);
        await practiceStorage.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(_CuratedCatalog()),
            learningRepositoryProvider.overrideWithValue(learning),
            practiceStorageRepositoryProvider.overrideWithValue(
              practiceStorage,
            ),
          ],
          child: const BunlyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // TodayScreen highlights SRS due queue separately from self-assessment status.
      expect(find.text('1 mẫu đến hạn ôn'), findsOneWidget);
      final todayScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('grammar-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _revealAndTap(
        tester,
        find.text('Ôn ngay (2 câu)'),
        scrollable: todayScroll,
      );
      expect(find.byType(CuratedPracticeSessionScreen), findsOneWidget);

      Finder sessionScroll() => find
          .descendant(
            of: find.byType(CuratedPracticeSessionScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // Q1: Submit wrong independent answer -> triggers feedback + retry button.
      await _revealAndTap(tester, find.text('行く'), scrollable: sessionScroll());
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-submit-btn')),
        scrollable: sessionScroll(),
      );
      await _reveal(
        tester,
        find.text('Chưa chính xác'),
        scrollable: sessionScroll(),
      );
      expect(find.text('Chưa chính xác'), findsOneWidget);
      expect(practiceStorage.attempts.length, 1);
      expect(practiceStorage.attempts.single.isFirstIndependent, isTrue);
      expect(practiceStorage.attempts.single.isCorrect, isFalse);

      // Retry Q1 correctly -> recorded as non-independent retry, does NOT overwrite initial wrong.
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-retry-btn')),
        scrollable: sessionScroll(),
      );
      await _revealAndTap(
        tester,
        find.text('行った'),
        scrollable: sessionScroll(),
        delta: -150,
      );
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-submit-btn')),
        scrollable: sessionScroll(),
      );
      await _reveal(
        tester,
        find.textContaining('Đã thử lại 1 lần. Điểm và lịch ôn giữ nguyên.'),
        scrollable: sessionScroll(),
      );
      expect(find.text('Chính xác'), findsOneWidget);
      expect(find.text('Bạn sửa đúng rồi, giỏi lắm!'), findsOneWidget);
      expect(
        find.textContaining('Đã thử lại 1 lần. Điểm và lịch ôn giữ nguyên.'),
        findsOneWidget,
      );
      expect(practiceStorage.attempts.length, 2);
      expect(practiceStorage.attempts[1].isFirstIndependent, isFalse);
      expect(practiceStorage.attempts[1].isCorrect, isTrue);

      // Advance to Q2 and tap Skip -> recorded as skipped (not counted in independent accuracy/SRS).
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-next-btn')),
        scrollable: sessionScroll(),
      );
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-skip-btn')),
        scrollable: sessionScroll(),
      );
      await _reveal(
        tester,
        find.text('Đã bỏ qua · Giữ lịch ôn'),
        scrollable: sessionScroll(),
      );
      expect(find.text('Đã bỏ qua · Giữ lịch ôn'), findsOneWidget);
      expect(find.text('Mình xem đáp án rồi thử lại sau nhé.'), findsOneWidget);

      // Summary screen verifies exact breakdown: 0/1 independent correct, 1 skipped, 1 retry.
      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('curated-next-btn')),
        scrollable: sessionScroll(),
      );
      expect(find.text('Đúng 0/1 câu lần đầu'), findsOneWidget);
      expect(find.text('Bỏ qua 1 câu · Thử lại thêm 1 lần'), findsOneWidget);

      // Return to Today -> open Progress tab -> verify real 0% and weak mistake g1, then open Error Notebook.
      await _revealAndTap(
        tester,
        find.text('Xong'),
        scrollable: sessionScroll(),
      );
      await tester.tap(find.text('Tiến độ'));
      await tester.pumpAndSettle();

      final progressScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('progress')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _reveal(
        tester,
        find.text('0%'),
        scrollable: progressScroll,
        delta: 200,
      );
      expect(find.text('0%'), findsOneWidget);
      await _revealAndTap(
        tester,
        find.text('Mở sổ lỗi cần ôn (1)'),
        scrollable: progressScroll,
        delta: 200,
      );

      expect(find.byType(PracticeHistoryScreen), findsOneWidget);
      expect(find.text('1 lỗi cần ôn'), findsOneWidget);
      final errorScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('practice-errors')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _reveal(
        tester,
        find.text('Đáp án chuẩn: 行った'),
        scrollable: errorScroll,
      );
      expect(find.text('Câu trả lời của bạn: 行く'), findsOneWidget);
      expect(find.text('Đáp án chuẩn: 行った'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'M3-01 & M3-03: OCR confidence indicator, post-processed badge, sentence chip selection, and 100% offline OnDeviceGrammarDetector span highlight on unseen sentence',
    (tester) async {
      final auth = SessionAuth()..user = const AppUser('u1', 'u1@bunly.edu.vn');
      final learning = PersonalFake();
      final ocr = FakeOcrRepository(
        nextDraft: OcrDraft(
          draftId: 'ocr-m3',
          text: '北海道 で スキー を した こと が あります 。\nまだ 東京 へ 行きたい です 。',
          rawText: '北海道 で スキー を した こと が あります 。\nまだ 東京 へ 行きたい です 。',
          averageConfidence: 0.78,
          minConfidence: 0.62,
          latencyMs: 18,
          lines: const [
            OcrLine(text: '北海道でスキーをしたことがあります。', confidence: 0.94),
            OcrLine(text: 'まだ東京へ行きたいです。', confidence: 0.62),
          ],
        ),
      );
      final practiceStorage = FakePracticeStorageRepository();
      addTearDown(() async {
        await auth.controller.close();
        await auth.recoveryController.close();
        await closeLearning(learning);
        await practiceStorage.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configProvider.overrideWithValue(const AppConfig(connected: false)),
            authRepositoryProvider.overrideWithValue(auth),
            grammarRepositoryProvider.overrideWithValue(_CuratedCatalog()),
            learningRepositoryProvider.overrideWithValue(learning),
            practiceStorageRepositoryProvider.overrideWithValue(
              practiceStorage,
            ),
            ocrRepositoryProvider.overrideWithValue(ocr),
          ],
          child: MaterialApp(
            theme: bunlyTheme(Brightness.light),
            home: const SentenceReviewScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final reviewScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-review')),
            matching: find.byType(Scrollable),
          )
          .first;

      await _revealAndTap(
        tester,
        find.byKey(const ValueKey('ocr-gallery-button')),
        scrollable: reviewScroll,
      );

      // Learner-friendly OCR summary shows gentle warning without developer telemetry.
      expect(find.byKey(const ValueKey('ocr-review-summary')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ocr-low-confidence-warning')),
        findsOneWidget,
      );
      expect(find.textContaining('Một vài chữ hơi mờ'), findsOneWidget);
      expect(find.textContaining('18 ms'), findsNothing);
      expect(find.textContaining('62%'), findsNothing);
      expect(find.textContaining('Đã làm sạch khoảng trắng'), findsNothing);
      expect(find.textContaining('So với chữ nhận được'), findsNothing);

      // Tap the first candidate sentence chip to focus on the unseen sentence.
      await _revealAndTap(
        tester,
        find.widgetWithText(ChoiceChip, '北海道でスキーをしたことがあります。'),
        scrollable: reviewScroll,
        delta: -150,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('sentence-input')))
            .controller!
            .text,
        '北海道でスキーをしたことがあります。',
      );

      // Confirm in 100% offline mode -> OnDeviceGrammarDetector matches N4 〜たことがある with span & friendly badge!
      await tester.tap(find.byKey(const ValueKey('sentence-primary-cta')));
      await tester.pumpAndSettle();

      expect(find.byType(SentenceResultScreen), findsOneWidget);
      expect(find.text('Đọc từ ảnh'), findsOneWidget);
      expect(find.textContaining('Chưa qua AI'), findsNothing);
      expect(find.textContaining('Hybrid AI'), findsNothing);

      final resultScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('sentence-result')),
            matching: find.byType(Scrollable),
          )
          .first;
      await _reveal(
        tester,
        find.text('〜たことがある'),
        scrollable: resultScroll,
        delta: 180,
      );
      expect(find.text('N4'), findsOneWidget);
      expect(find.text('〜たことがある'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ondevice-confidence-g1')),
        findsOneWidget,
      );
      expect(find.textContaining('したことがあります'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'scanJapaneseTextProvider stays alive across external picker pause',
    () async {
      final delayedOcr = _DelayedDisposeCheckingOcrRepository();
      final container = ProviderContainer(
        overrides: [
          ocrRepositoryProvider.overrideWith((ref) {
            ref.onDispose(() => unawaited(delayedOcr.dispose()));
            return delayedOcr;
          }),
        ],
      );
      addTearDown(container.dispose);

      final draft = await container.read(scanJapaneseTextProvider)(
        OcrSource.gallery,
      );
      expect(draft?.text, '本を読んでいます。');
      expect(delayedOcr.wasDisposed, isFalse);

      container.dispose();
      expect(delayedOcr.wasDisposed, isTrue);
    },
  );
}

class _DelayedDisposeCheckingOcrRepository implements OcrRepository {
  bool wasDisposed = false;

  @override
  Future<OcrDraft?> scan(OcrSource source) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (wasDisposed) return null;
    return OcrDraft(draftId: 'delayed-1', text: '本を読んでいます。');
  }

  @override
  Future<OcrDraft?> scanFilePath(String path) async => null;

  @override
  Future<void> dispose() async {
    wasDisposed = true;
  }
}
