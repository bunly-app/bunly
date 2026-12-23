import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/analysis/domain/ai_coach.dart';
import 'package:bunly/features/analysis/domain/grammar_analysis.dart';
import 'package:bunly/features/analysis/presentation/sentence_result_screen.dart';
import 'package:bunly/features/auth/domain/auth_repository.dart';
import 'package:bunly/features/grammar/domain/grammar_point.dart';
import 'package:bunly/features/grammar/presentation/grammar_detail_screen.dart';
import 'package:bunly/features/practice/domain/practice_engine.dart';
import 'package:bunly/features/practice/domain/practice_storage.dart';
import 'package:bunly/features/practice/domain/scene_session.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/presentation/dialogue_screen.dart';
import 'package:bunly/features/practice/presentation/practice_screen.dart';
import 'package:bunly/features/practice/presentation/scene_screen.dart';
import 'package:bunly/features/practice/presentation/tutor_screen.dart';
import 'package:bunly/features/practice/presentation/writing_practice_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_practice_storage.dart';

const _samplePoint = GrammarPoint(
  id: '10000000-0000-0000-0000-000000000001',
  pattern: '〜たことがある',
  level: 'N4',
  category: 'experience',
  meaning: 'Đã từng làm việc gì',
  formula: 'Động từ thể た + ことがある',
  usage: 'Diễn tả trải nghiệm trong quá khứ.',
  examples: [GrammarExample('日本へ行ったことがあります。', 'Tôi đã từng đến Nhật Bản.')],
);

class _FakeAiCoachRepository implements AiCoachRepository {
  int evaluateCalls = 0;
  int qaCalls = 0;
  int mistakeCalls = 0;
  int dialogueCalls = 0;
  String? lastQuestion;
  String? lastLearnerSentence;
  String? lastChosenAnswer;
  WritingFeedbackResult? nextWritingFeedback;

  @override
  Future<WritingFeedbackResult> evaluateWriting({
    required String requestId,
    required GrammarPoint point,
    required String promptVi,
    required String learnerSentence,
    String referenceJa = '',
    bool isVoice = false,
  }) async {
    evaluateCalls++;
    lastLearnerSentence = learnerSentence;
    return nextWritingFeedback ??
        WritingFeedbackResult(
          requestId: requestId,
          meaningOk: true,
          grammarOk: false,
          naturalnessLabel: 'Cần chỉnh nhẹ',
          feedbackVi:
              'Bạn cần chia 行く sang thể た (行った) khi nói về trải nghiệm.',
          issuesVi: const ['行く → 行った trước ことがあります。'],
          improvedSentenceJa: '日本に行ったことがあります。',
          improvedNoteVi: 'Dùng に hoặc へ đều tự nhiên.',
        );
  }

  @override
  Future<GrammarQaResult> askGrammar({
    required String requestId,
    required GrammarPoint point,
    required String questionVi,
    String learnerSentence = '',
  }) async {
    qaCalls++;
    lastQuestion = questionVi;
    lastLearnerSentence = learnerSentence;
    return GrammarQaResult(
      requestId: requestId,
      answerVi: '〜た kể hành động quá khứ; 〜たことがある nhấn mạnh trải nghiệm.',
      examples: const [
        GrammarCoachExample(
          japanese: '寿司を食べたことがあります。',
          vietnamese: 'Tôi đã từng ăn sushi.',
        ),
      ],
      tipVi: 'Nhận diện qua trạng từ chỉ trải nghiệm.',
    );
  }

  @override
  Future<PracticeMistakeExplanationResult> explainPracticeMistake({
    required String requestId,
    required String pattern,
    String grammarId = '',
    String meaningVi = '',
    String formula = '',
    required String prompt,
    required String chosenAnswer,
    required String correctAnswer,
    String baseExplanationVi = '',
  }) async {
    mistakeCalls++;
    lastChosenAnswer = chosenAnswer;
    return PracticeMistakeExplanationResult(
      requestId: requestId,
      whyWrongVi: '「行く」 là thể từ điển, còn mẫu 〜たことがある yêu cầu thể た.',
      rememberTipVi:
          'Cứ thấy ことがあります chỉ trải nghiệm thì chia động từ sang Vた.',
    );
  }

  @override
  Future<DialogueHintResult> getDialogueHint({
    required String requestId,
    required String sceneTitle,
    required String goalVi,
    required String promptJa,
    String promptVi = '',
    required String sampleJa,
    String learnerAttempt = '',
  }) async {
    dialogueCalls++;
    lastLearnerSentence = learnerAttempt;
    return DialogueHintResult(
      requestId: requestId,
      feedbackVi: 'Thử dùng trợ từ に và kết thúc lịch sự với ことがあります。',
      suggestedJa: '富士山に登ったことがあります。',
      readingNoteVi: 'ふじさんに のぼった ことが あります。',
    );
  }
}

Future<ProviderContainer> _readyContainer(List<Override> overrides) async {
  final container = ProviderContainer(overrides: overrides);
  await container.read(userProvider.future);
  return container;
}

Widget _app(Widget child, ProviderContainer container) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: bunlyTheme(Brightness.light), home: child),
    );

void main() {
  testWidgets(
    'SentenceResultScreen renders translationVi and contextNoteVi when present',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = await _readyContainer([
        databaseProvider.overrideWithValue(db),
        userProvider.overrideWith((_) => Stream.value(const AppUser('u', ''))),
      ]);
      addTearDown(container.dispose);
      final analysis = GrammarAnalysisResult(
        requestId: '40000000-0000-0000-0000-000000000001',
        text: '日本へ行ったことがあります。',
        translationVi: 'Tôi đã từng đến Nhật Bản.',
        isLiveAi: true,
        matches: const [
          GrammarAnalysisMatch(
            grammarId: '10000000-0000-0000-0000-000000000001',
            point: _samplePoint,
            contextNoteVi: 'Diễn tả trải nghiệm từng đến Nhật trong quá khứ.',
          ),
        ],
      );

      await tester.pumpWidget(
        _app(SentenceResultScreen(analysis: analysis), container),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('sentence-ai-translation')),
        findsOneWidget,
      );
      expect(find.text('Tôi đã từng đến Nhật Bản.'), findsOneWidget);
      expect(
        find.byKey(
          const ValueKey(
            'ai-context-note-10000000-0000-0000-0000-000000000001',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Diễn tả trải nghiệm từng đến Nhật trong quá khứ.'),
        findsOneWidget,
      );
      expect(find.text('Phân tích AI'), findsOneWidget);
    },
  );

  testWidgets(
    'WritingPracticeScreen evaluates 3 dimensions with AI and hides button when disabled',
    (tester) async {
      final fake = _FakeAiCoachRepository();
      final containerOn = ProviderContainer(
        overrides: [aiCoachRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(containerOn.dispose);
      await tester.pumpWidget(
        _app(const WritingPracticeScreen(point: _samplePoint), containerOn),
      );
      await tester.enterText(find.byType(TextField), '日本へ行くことがあります。');
      await tester.pump();
      final compareBtn = find.text('Đối chiếu câu tham khảo');
      await tester.scrollUntilVisible(
        compareBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(compareBtn);
      await tester.pumpAndSettle();

      final btn = find.byKey(const ValueKey('writing-ai-evaluate-button'));
      await tester.scrollUntilVisible(
        btn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(fake.evaluateCalls, 1);
      expect(fake.lastLearnerSentence, '日本へ行くことがあります。');
      expect(find.text('Ý nghĩa: Đạt'), findsOneWidget);
      expect(find.text('Ngữ pháp: Chưa khớp'), findsOneWidget);
      expect(find.text('Độ tự nhiên: Cần chỉnh nhẹ'), findsOneWidget);
      expect(find.text('日本に行ったことがあります。'), findsOneWidget);

      final retryBtn = find.text('Tự sửa và thử lại');
      await tester.scrollUntilVisible(
        retryBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(retryBtn);
      await tester.pumpAndSettle();
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Đối chiếu câu tham khảo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Đối chiếu câu tham khảo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đối chiếu câu tham khảo'));
      await tester.pumpAndSettle();
      expect(find.text('Ý nghĩa: Đạt'), findsNothing);

      // Verify button is hidden when AI coach is disabled.
      final containerOff = ProviderContainer(
        overrides: [aiCoachRepositoryProvider.overrideWithValue(null)],
      );
      addTearDown(containerOff.dispose);
      await tester.pumpWidget(
        _app(
          const WritingPracticeScreen(
            key: ValueKey('off'),
            point: _samplePoint,
          ),
          containerOff,
        ),
      );
      await tester.enterText(find.byType(TextField), '日本に行ったことがあります。');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Đối chiếu câu tham khảo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Đối chiếu câu tham khảo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đối chiếu câu tham khảo'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('writing-ai-evaluate-button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'GrammarDetailScreen supports 1-tap AI chip Q&A and saves answer into local notes',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = _FakeAiCoachRepository();
      final container = await _readyContainer([
        databaseProvider.overrideWithValue(db),
        userProvider.overrideWith((_) => Stream.value(const AppUser('u1', ''))),
        aiCoachRepositoryProvider.overrideWithValue(fake),
      ]);
      addTearDown(container.dispose);
      await tester.pumpWidget(
        _app(const GrammarDetailScreen(point: _samplePoint), container),
      );
      await tester.pumpAndSettle();

      final chip = find.text('Khác gì mẫu dễ nhầm?');
      await tester.scrollUntilVisible(
        chip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(fake.qaCalls, 1);
      expect(fake.lastQuestion, 'Khác gì mẫu dễ nhầm?');
      expect(find.byKey(const ValueKey('grammar-ai-answer')), findsOneWidget);
      expect(find.text('寿司を食べたことがあります。'), findsOneWidget);

      final saveBtn = find.byKey(const ValueKey('grammar-ai-save-note'));
      await tester.scrollUntilVisible(
        saveBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      final notes = await db.select(db.localNotes).get();
      expect(notes.length, 1);
      expect(notes.single.content, contains('寿司を食べたことがあります。'));
    },
  );

  testWidgets(
    'CuratedPracticeSessionScreen shows AI mistake button only on wrong answers and caches result',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = _FakeAiCoachRepository();
      final storage = FakePracticeStorageRepository();
      final q = CuratedPracticeQuestion(
        id: '20000000-0000-0000-0000-000000000001',
        grammarId: '10000000-0000-0000-0000-000000000001',
        contentVersion: 1,
        type: PracticeBankType.mcq,
        prompt: '日本へ（　）ことがあります。',
        options: ['行く', '行った', '行き', '行って'],
        correctOptionIndex: 1,
        explanationVi: 'Dùng động từ thể た trước ことがある.',
      );
      final container = await _readyContainer([
        databaseProvider.overrideWithValue(db),
        userProvider.overrideWith((_) => Stream.value(const AppUser('u1', ''))),
        practiceStorageRepositoryProvider.overrideWithValue(storage),
        aiCoachRepositoryProvider.overrideWithValue(fake),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _app(
          CuratedPracticeSessionScreen(
            questions: [q],
            pool: [q],
            catalogById: const {
              '10000000-0000-0000-0000-000000000001': _samplePoint,
            },
            source: PracticeSessionSource.custom,
          ),
          container,
        ),
      );
      await tester.pumpAndSettle();

      // Choose wrong option '行く'.
      final wrongOption = find.text('行く');
      await tester.ensureVisible(wrongOption);
      await tester.tap(wrongOption);
      await tester.pumpAndSettle();

      final submitBtn = find.byKey(const ValueKey('curated-submit-btn'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      final explainBtn = find.byKey(
        const ValueKey('practice-ai-explain-mistake-btn'),
      );
      await tester.scrollUntilVisible(
        explainBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(explainBtn);
      await tester.pumpAndSettle();
      expect(explainBtn, findsOneWidget);
      await tester.tap(explainBtn);
      await tester.pumpAndSettle();

      expect(fake.mistakeCalls, 1);
      expect(fake.lastChosenAnswer, '行く');
      expect(
        find.byKey(const ValueKey('practice-ai-mistake-card')),
        findsOneWidget,
      );
      expect(
        find.text('「行く」 là thể từ điển, còn mẫu 〜たことがある yêu cầu thể た.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'DialogueScreen shows AI phrasing hint after an off-script answer and hides it when disabled',
    (tester) async {
      final fake = _FakeAiCoachRepository();
      final containerOn = ProviderContainer(
        overrides: [aiCoachRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(containerOn.dispose);
      await tester.pumpWidget(_app(const DialogueScreen(), containerOn));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '富士山を登った');
      await tester.pump();
      final replyBtn = find.text('Trả lời');
      await tester.scrollUntilVisible(
        replyBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(replyBtn);
      await tester.pumpAndSettle();
      await tester.tap(replyBtn);
      await tester.pumpAndSettle();

      final hintBtn = find.byKey(const ValueKey('dialogue-ai-hint-btn'));
      await tester.scrollUntilVisible(
        hintBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(hintBtn);
      await tester.pumpAndSettle();
      expect(hintBtn, findsOneWidget);
      await tester.tap(hintBtn);
      await tester.pumpAndSettle();

      expect(fake.dialogueCalls, 1);
      expect(fake.lastLearnerSentence, '富士山を登った');
      expect(
        find.byKey(const ValueKey('dialogue-ai-hint-card')),
        findsOneWidget,
      );
      expect(find.text('富士山に登ったことがあります。'), findsOneWidget);

      final containerOff = ProviderContainer(
        overrides: [aiCoachRepositoryProvider.overrideWithValue(null)],
      );
      addTearDown(containerOff.dispose);
      await tester.pumpWidget(
        _app(const DialogueScreen(key: ValueKey('dlg-off')), containerOff),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '富士山を登った');
      await tester.pump();
      expect(find.byKey(const ValueKey('dialogue-ai-hint-btn')), findsNothing);
    },
  );

  testWidgets(
    'TutorScreen automatically uses AI to grade creative valid and invalid answers',
    (tester) async {
      final fakeStore = _MemoryTutorStore();
      final fakeAi = _FakeAiCoachRepository()
        ..nextWritingFeedback = WritingFeedbackResult(
          requestId: '50000000-0000-0000-0000-000000000001',
          meaningOk: false,
          grammarOk: false,
          naturalnessLabel: 'Chưa tự nhiên',
          feedbackVi: 'Câu 「に大」 chưa rõ nghĩa và chưa dùng mẫu 〜たい.',
          issuesVi: const ['Cần thêm động từ thể ます bỏ ます + たいです。'],
          improvedSentenceJa: '映画を見たいです。',
          improvedNoteVi: 'Ví dụ nói muốn xem phim.',
        );
      final container = ProviderContainer(
        overrides: [
          tutorLessonProvider.overrideWithValue(TutorLesson(fakeStore)),
          tutorVoiceProvider.overrideWith((_) async => false),
          aiCoachRepositoryProvider.overrideWithValue(fakeAi),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(const TutorScreen(id: taiId), container));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'に大');
      await tester.pump();
      final submitBtn = find.byKey(const ValueKey('tutor-submit'));
      await tester.scrollUntilVisible(
        submitBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeAi.evaluateCalls, 1);
      expect(find.byKey(const ValueKey('tutor-ai-feedback')), findsOneWidget);
      expect(
        find.text('Câu 「に大」 chưa rõ nghĩa và chưa dùng mẫu 〜たい.'),
        findsOneWidget,
      );
      expect(fakeStore.saved[taiId], isNull);

      // Now submit a creative valid sentence outside the local regex.
      fakeAi.nextWritingFeedback = WritingFeedbackResult(
        requestId: '50000000-0000-0000-0000-000000000002',
        meaningOk: true,
        grammarOk: true,
        naturalnessLabel: 'Tự nhiên',
        feedbackVi: 'Câu rất tự nhiên và đúng mẫu 〜たい!',
        issuesVi: const [],
        improvedSentenceJa: '温泉に入りたいです。',
        improvedNoteVi: '',
      );
      await tester.enterText(find.byType(TextField), '温泉に入りたいです。');
      await tester.pump();
      await tester.scrollUntilVisible(
        submitBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeAi.evaluateCalls, 2);
      expect(fakeStore.saved[taiId]?.stage, TutorStage.cafe);
      expect(find.text('Câu rất tự nhiên và đúng mẫu 〜たい!'), findsOneWidget);
    },
  );

  testWidgets(
    'SceneScreen free input automatically uses AI when local rule returns uncertain',
    (tester) async {
      final sceneStore = _MemorySceneStore();
      final fakeAi = _FakeAiCoachRepository()
        ..nextWritingFeedback = WritingFeedbackResult(
          requestId: '50000000-0000-0000-0000-000000000003',
          meaningOk: true,
          grammarOk: true,
          naturalnessLabel: 'Tự nhiên',
          feedbackVi: 'Câu xin phép lịch sự và rất phù hợp tình huống!',
          issuesVi: const [],
          improvedSentenceJa: 'カメラを使ってもいいですか。',
          improvedNoteVi: '',
        );
      final container = ProviderContainer(
        overrides: [
          sceneStoreProvider.overrideWithValue(sceneStore),
          aiCoachRepositoryProvider.overrideWithValue(fakeAi),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(const SceneScreen(), container));
      await tester.pumpAndSettle();

      final customBtn = find.text('Tự gõ câu khác');
      await tester.ensureVisible(customBtn);
      await tester.tap(customBtn);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'カメラを使ってもいいですか。');
      await tester.pump();
      final sendBtn = find.text('Gửi câu');
      await tester.ensureVisible(sendBtn);
      await tester.tap(sendBtn);
      await tester.pumpAndSettle();

      expect(fakeAi.evaluateCalls, 1);
      expect(sceneStore.lastSaved, isNotNull);
      expect(find.byKey(const ValueKey('scene-ai-feedback')), findsOneWidget);
      expect(
        find.text('Câu xin phép lịch sự và rất phù hợp tình huống!'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SceneScreen commits active Japanese IME composing text on submit',
    (tester) async {
      final sceneStore = _MemorySceneStore();
      final fakeAi = _FakeAiCoachRepository()
        ..nextWritingFeedback = WritingFeedbackResult(
          requestId: '50000000-0000-0000-0000-000000000004',
          meaningOk: true,
          grammarOk: true,
          naturalnessLabel: 'Tự nhiên',
          feedbackVi: 'Đã nhận câu đang gõ IME và đánh giá đúng!',
          issuesVi: const [],
          improvedSentenceJa: 'カメラで撮ってもいいですか。',
          improvedNoteVi: '',
        );
      final container = ProviderContainer(
        overrides: [
          sceneStoreProvider.overrideWithValue(sceneStore),
          aiCoachRepositoryProvider.overrideWithValue(fakeAi),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(const SceneScreen(), container));
      await tester.pumpAndSettle();

      final customBtn = find.text('Tự gõ câu khác');
      await tester.ensureVisible(customBtn);
      await tester.tap(customBtn);
      await tester.pumpAndSettle();

      final fieldWidget = tester.widget<TextField>(find.byType(TextField));
      fieldWidget.controller!.value = const TextEditingValue(
        text: 'カメラで撮ってもいいですか。',
        selection: TextSelection.collapsed(offset: 13),
        composing: TextRange(start: 0, end: 13),
      );
      await tester.pump();

      final sendBtn = find.text('Gửi câu');
      await tester.ensureVisible(sendBtn);
      await tester.pumpAndSettle();
      await tester.tap(sendBtn);
      await tester.pumpAndSettle();

      expect(fakeAi.evaluateCalls, 1);
      expect(sceneStore.lastSaved, isNotNull);
      expect(find.byKey(const ValueKey('scene-ai-feedback')), findsOneWidget);
    },
  );
}

class _MemoryTutorStore implements TutorStore {
  final Map<String, TutorCheckpoint> saved = {};

  @override
  Future<Map<String, TutorCheckpoint>> readAll() async => Map.of(saved);

  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    saved[id] = point;
  }
}

class _MemorySceneStore implements SceneStore {
  LessonCheckpoint? lastSaved;

  @override
  Future<LessonCheckpoint?> read() async => lastSaved;

  @override
  Future<void> save(LessonCheckpoint? point) async {
    lastSaved = point;
  }
}
