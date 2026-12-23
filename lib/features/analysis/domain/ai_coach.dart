import '../../grammar/domain/grammar_point.dart';
import 'grammar_analysis.dart';

final RegExp _coachUuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

class WritingFeedbackResult {
  WritingFeedbackResult({
    required this.requestId,
    required this.meaningOk,
    required this.grammarOk,
    required this.naturalnessLabel,
    required this.feedbackVi,
    required List<String> issuesVi,
    required this.improvedSentenceJa,
    required this.improvedNoteVi,
    this.remainingQuota,
  }) : issuesVi = List.unmodifiable(issuesVi);

  final String requestId;
  final bool meaningOk;
  final bool grammarOk;
  final String naturalnessLabel;
  final String feedbackVi;
  final List<String> issuesVi;
  final String improvedSentenceJa;
  final String improvedNoteVi;
  final int? remainingQuota;
}

class GrammarCoachExample {
  const GrammarCoachExample({required this.japanese, required this.vietnamese});

  final String japanese;
  final String vietnamese;
}

class GrammarQaResult {
  GrammarQaResult({
    required this.requestId,
    required this.answerVi,
    required List<GrammarCoachExample> examples,
    required this.tipVi,
    this.remainingQuota,
  }) : examples = List.unmodifiable(examples);

  final String requestId;
  final String answerVi;
  final List<GrammarCoachExample> examples;
  final String tipVi;
  final int? remainingQuota;
}

class PracticeMistakeExplanationResult {
  const PracticeMistakeExplanationResult({
    required this.requestId,
    required this.whyWrongVi,
    required this.rememberTipVi,
    this.remainingQuota,
  });

  final String requestId;
  final String whyWrongVi;
  final String rememberTipVi;
  final int? remainingQuota;
}

class DialogueHintResult {
  const DialogueHintResult({
    required this.requestId,
    required this.feedbackVi,
    required this.suggestedJa,
    required this.readingNoteVi,
    this.remainingQuota,
  });

  final String requestId;
  final String feedbackVi;
  final String suggestedJa;
  final String readingNoteVi;
  final int? remainingQuota;
}

abstract interface class AiCoachRepository {
  Future<WritingFeedbackResult> evaluateWriting({
    required String requestId,
    required GrammarPoint point,
    required String promptVi,
    required String learnerSentence,
    String referenceJa = '',
    bool isVoice = false,
  });

  Future<GrammarQaResult> askGrammar({
    required String requestId,
    required GrammarPoint point,
    required String questionVi,
    String learnerSentence = '',
  });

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
  });

  Future<DialogueHintResult> getDialogueHint({
    required String requestId,
    required String sceneTitle,
    required String goalVi,
    required String promptJa,
    String promptVi = '',
    required String sampleJa,
    String learnerAttempt = '',
  });
}

class ExplainPracticeMistake {
  const ExplainPracticeMistake(this.repository);

  final AiCoachRepository repository;

  Future<PracticeMistakeExplanationResult> call({
    required String requestId,
    required String pattern,
    String grammarId = '',
    String meaningVi = '',
    String formula = '',
    required String prompt,
    required String chosenAnswer,
    required String correctAnswer,
    String baseExplanationVi = '',
  }) {
    final normalizedId = requestId.trim().toLowerCase();
    if (!_coachUuidPattern.hasMatch(normalizedId)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Mã yêu cầu không hợp lệ.',
      );
    }
    if (hasUnpairedSurrogates(chosenAnswer) ||
        hasUnpairedSurrogates(correctAnswer) ||
        hasUnpairedSurrogates(prompt)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Nội dung chứa ký tự Unicode không hợp lệ.',
      );
    }
    final cleanChosen = normalizeAnalysisText(chosenAnswer);
    final cleanCorrect = normalizeAnalysisText(correctAnswer);
    final cleanPrompt = normalizeAnalysisText(prompt);
    if (cleanChosen.isEmpty ||
        cleanChosen.runes.length > 500 ||
        cleanCorrect.isEmpty ||
        cleanCorrect.runes.length > 500 ||
        cleanPrompt.isEmpty ||
        cleanPrompt.runes.length > 1000) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Không thể giải thích câu hỏi này do dữ liệu không hợp lệ.',
      );
    }
    return repository.explainPracticeMistake(
      requestId: normalizedId,
      pattern: pattern.trim(),
      grammarId: grammarId.trim(),
      meaningVi: meaningVi.trim(),
      formula: formula.trim(),
      prompt: cleanPrompt,
      chosenAnswer: cleanChosen,
      correctAnswer: cleanCorrect,
      baseExplanationVi: baseExplanationVi.trim(),
    );
  }
}

class GetDialogueHint {
  const GetDialogueHint(this.repository);

  final AiCoachRepository repository;

  Future<DialogueHintResult> call({
    required String requestId,
    required String sceneTitle,
    required String goalVi,
    required String promptJa,
    String promptVi = '',
    required String sampleJa,
    String learnerAttempt = '',
  }) {
    final normalizedId = requestId.trim().toLowerCase();
    if (!_coachUuidPattern.hasMatch(normalizedId)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Mã yêu cầu không hợp lệ.',
      );
    }
    if (hasUnpairedSurrogates(learnerAttempt) ||
        hasUnpairedSurrogates(promptJa) ||
        hasUnpairedSurrogates(sampleJa)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Nội dung chứa ký tự Unicode không hợp lệ.',
      );
    }
    final cleanAttempt = normalizeAnalysisText(learnerAttempt);
    if (cleanAttempt.runes.length > 500) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Câu trả lời tối đa 500 ký tự.',
      );
    }
    return repository.getDialogueHint(
      requestId: normalizedId,
      sceneTitle: sceneTitle.trim(),
      goalVi: goalVi.trim(),
      promptJa: promptJa.trim(),
      promptVi: promptVi.trim(),
      sampleJa: sampleJa.trim(),
      learnerAttempt: cleanAttempt,
    );
  }
}

class EvaluateLearnerSentence {
  const EvaluateLearnerSentence(this.repository);

  final AiCoachRepository repository;

  Future<WritingFeedbackResult> call({
    required String requestId,
    required GrammarPoint point,
    required String promptVi,
    required String learnerSentence,
    String referenceJa = '',
    bool isVoice = false,
  }) {
    final normalizedId = requestId.trim().toLowerCase();
    if (!_coachUuidPattern.hasMatch(normalizedId)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Mã yêu cầu không hợp lệ.',
      );
    }
    if (hasUnpairedSurrogates(learnerSentence)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Câu nhập chứa ký tự Unicode không hợp lệ.',
      );
    }
    final normalized = normalizeAnalysisText(learnerSentence);
    final length = normalized.runes.length;
    if (length < 1 || length > analysisMaxCodepoints) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Nhập câu từ 1 đến 1000 ký tự để AI góp ý.',
      );
    }
    return repository.evaluateWriting(
      requestId: normalizedId,
      point: point,
      promptVi: promptVi.trim(),
      learnerSentence: normalized,
      referenceJa: referenceJa.trim(),
      isVoice: isVoice,
    );
  }
}

class AskGrammarCoach {
  const AskGrammarCoach(this.repository);

  final AiCoachRepository repository;

  Future<GrammarQaResult> call({
    required String requestId,
    required GrammarPoint point,
    required String questionVi,
    String learnerSentence = '',
  }) {
    final normalizedId = requestId.trim().toLowerCase();
    if (!_coachUuidPattern.hasMatch(normalizedId)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Mã yêu cầu không hợp lệ.',
      );
    }
    if (hasUnpairedSurrogates(questionVi) ||
        hasUnpairedSurrogates(learnerSentence)) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Nội dung chứa ký tự Unicode không hợp lệ.',
      );
    }
    final normalizedQuestion = normalizeAnalysisText(questionVi);
    final qLen = normalizedQuestion.runes.length;
    if (qLen < 1 || qLen > 500) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Nhập câu hỏi từ 1 đến 500 ký tự.',
      );
    }
    final normalizedSentence = normalizeAnalysisText(learnerSentence);
    if (normalizedSentence.runes.length > analysisMaxCodepoints) {
      throw const AnalysisException(
        AnalysisFailureKind.invalidInput,
        message: 'Câu tiếng Nhật tối đa 1000 ký tự.',
      );
    }
    return repository.askGrammar(
      requestId: normalizedId,
      point: point,
      questionVi: normalizedQuestion,
      learnerSentence: normalizedSentence,
    );
  }
}
