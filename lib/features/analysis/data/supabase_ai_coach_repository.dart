import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../grammar/domain/grammar_point.dart';
import '../domain/ai_coach.dart';
import '../domain/grammar_analysis.dart';

bool _isNetworkError(Object error) =>
    error is SocketException ||
    error.runtimeType.toString().contains('ClientException');

class SupabaseAiCoachRepository implements AiCoachRepository {
  SupabaseAiCoachRepository(
    this.client, {
    this.timeout = const Duration(seconds: 40),
  });

  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<WritingFeedbackResult> evaluateWriting({
    required String requestId,
    required GrammarPoint point,
    required String promptVi,
    required String learnerSentence,
    String referenceJa = '',
    bool isVoice = false,
  }) async {
    final map = await _invoke(
      requestId: requestId,
      mode: 'evaluate_writing',
      payload: {
        if (_looksLikeUuid(point.id)) 'grammar_id': point.id,
        'pattern': point.pattern,
        'meaning_vi': point.meaning,
        'formula': point.formula,
        'prompt_vi': promptVi,
        'learner_sentence': learnerSentence,
        'reference_ja': referenceJa,
        'is_voice': isVoice,
      },
    );
    final rawData = map['data'];
    if (rawData is! Map) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Phản hồi góp ý chưa đúng định dạng.',
      );
    }
    final data = Map<String, dynamic>.from(rawData);
    final meaningOk = data['meaning_ok'];
    final grammarOk = data['grammar_ok'];
    final naturalness = data['naturalness_label'];
    final feedback = data['feedback_vi'];
    final rawIssues = data['issues_vi'];
    final improvedJa = data['improved_sentence_ja'];
    final improvedNote = data['improved_note_vi'];
    if (meaningOk is! bool ||
        grammarOk is! bool ||
        naturalness is! String ||
        feedback is! String ||
        rawIssues is! List ||
        improvedJa is! String ||
        improvedNote is! String) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Dữ liệu góp ý không đầy đủ. Vui lòng thử lại.',
      );
    }
    return WritingFeedbackResult(
      requestId: map['request_id'] as String? ?? requestId,
      meaningOk: meaningOk,
      grammarOk: grammarOk,
      naturalnessLabel: naturalness.trim(),
      feedbackVi: feedback.trim(),
      issuesVi: [
        for (final issue in rawIssues)
          if (issue is String && issue.trim().isNotEmpty) issue.trim(),
      ],
      improvedSentenceJa: improvedJa.trim(),
      improvedNoteVi: improvedNote.trim(),
      remainingQuota: (map['remaining_quota'] as num?)?.toInt(),
    );
  }

  @override
  Future<GrammarQaResult> askGrammar({
    required String requestId,
    required GrammarPoint point,
    required String questionVi,
    String learnerSentence = '',
  }) async {
    final map = await _invoke(
      requestId: requestId,
      mode: 'grammar_qa',
      payload: {
        if (_looksLikeUuid(point.id)) 'grammar_id': point.id,
        'pattern': point.pattern,
        'meaning_vi': point.meaning,
        'formula': point.formula,
        'usage_vi': point.usage,
        'question_vi': questionVi,
        if (learnerSentence.isNotEmpty) 'learner_sentence': learnerSentence,
      },
    );
    final rawData = map['data'];
    if (rawData is! Map) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Phản hồi giải thích chưa đúng định dạng.',
      );
    }
    final data = Map<String, dynamic>.from(rawData);
    final answerVi = data['answer_vi'];
    final rawExamples = data['examples'];
    final tipVi = data['tip_vi'];
    if (answerVi is! String || rawExamples is! List || tipVi is! String) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Dữ liệu giải thích chưa đầy đủ. Vui lòng thử lại.',
      );
    }
    final examples = <GrammarCoachExample>[];
    for (final item in rawExamples) {
      if (item is Map && item['ja'] is String && item['vi'] is String) {
        final ja = (item['ja'] as String).trim();
        final vi = (item['vi'] as String).trim();
        if (ja.isNotEmpty && vi.isNotEmpty) {
          examples.add(GrammarCoachExample(japanese: ja, vietnamese: vi));
        }
      }
    }
    return GrammarQaResult(
      requestId: map['request_id'] as String? ?? requestId,
      answerVi: answerVi.trim(),
      examples: examples,
      tipVi: tipVi.trim(),
      remainingQuota: (map['remaining_quota'] as num?)?.toInt(),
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
    final map = await _invoke(
      requestId: requestId,
      mode: 'explain_mistake',
      payload: {
        if (_looksLikeUuid(grammarId)) 'grammar_id': grammarId,
        'pattern': pattern,
        if (meaningVi.isNotEmpty) 'meaning_vi': meaningVi,
        if (formula.isNotEmpty) 'formula': formula,
        'prompt': prompt,
        'chosen_answer': chosenAnswer,
        'correct_answer': correctAnswer,
        if (baseExplanationVi.isNotEmpty)
          'base_explanation_vi': baseExplanationVi,
      },
    );
    final rawData = map['data'];
    if (rawData is! Map) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Phản hồi giải thích lỗi sai chưa đúng định dạng.',
      );
    }
    final data = Map<String, dynamic>.from(rawData);
    final whyWrong = data['why_wrong_vi'];
    final rememberTip = data['remember_tip_vi'];
    if (whyWrong is! String || rememberTip is! String) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Dữ liệu giải thích lỗi sai chưa đầy đủ.',
      );
    }
    return PracticeMistakeExplanationResult(
      requestId: map['request_id'] as String? ?? requestId,
      whyWrongVi: whyWrong.trim(),
      rememberTipVi: rememberTip.trim(),
      remainingQuota: (map['remaining_quota'] as num?)?.toInt(),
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
    final map = await _invoke(
      requestId: requestId,
      mode: 'dialogue_hint',
      payload: {
        'scene_title': sceneTitle,
        'goal_vi': goalVi,
        'prompt_ja': promptJa,
        if (promptVi.isNotEmpty) 'prompt_vi': promptVi,
        'sample_ja': sampleJa,
        if (learnerAttempt.isNotEmpty) 'learner_attempt': learnerAttempt,
      },
    );
    final rawData = map['data'];
    if (rawData is! Map) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Phản hồi gợi ý hội thoại chưa đúng định dạng.',
      );
    }
    final data = Map<String, dynamic>.from(rawData);
    final feedback = data['feedback_vi'];
    final suggested = data['suggested_ja'];
    final readingNote = data['reading_note_vi'];
    if (feedback is! String || suggested is! String || readingNote is! String) {
      throw AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: requestId,
        message: 'Dữ liệu gợi ý hội thoại chưa đầy đủ.',
      );
    }
    return DialogueHintResult(
      requestId: map['request_id'] as String? ?? requestId,
      feedbackVi: feedback.trim(),
      suggestedJa: suggested.trim(),
      readingNoteVi: readingNote.trim(),
      remainingQuota: (map['remaining_quota'] as num?)?.toInt(),
    );
  }

  bool _looksLikeUuid(String value) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(value);

  Future<Map<String, dynamic>> _invoke({
    required String requestId,
    required String mode,
    required Map<String, dynamic> payload,
  }) async {
    final session = client.auth.currentSession;
    if (session == null) {
      throw AnalysisException(
        AnalysisFailureKind.unauthenticated,
        requestId: requestId,
        message: 'Bạn cần đăng nhập để sử dụng trợ lý AI.',
      );
    }
    try {
      final response = await client.functions
          .invoke(
            'ai-coach',
            body: {
              'request_id': requestId,
              'mode': mode,
              'locale': 'vi',
              'payload': payload,
            },
          )
          .timeout(timeout);
      final map = _decodeObject(response.data);
      if (response.status == 202 || map['status'] == 'processing') {
        throw AnalysisException(
          AnalysisFailureKind.processing,
          requestId: map['request_id'] as String? ?? requestId,
          retryAfterMs: (map['retry_after_ms'] as num?)?.toInt() ?? 1000,
          retryable: true,
          message: 'Yêu cầu trước đó vẫn đang được xử lý.',
        );
      }
      return map;
    } on AnalysisException {
      rethrow;
    } on FunctionException catch (e) {
      throw _mapFunctionException(e, requestId);
    } on TimeoutException {
      throw AnalysisException(
        AnalysisFailureKind.timeout,
        requestId: requestId,
        retryable: true,
        message: 'Hết thời gian chờ (40s). Bạn có thể bấm thử lại.',
      );
    } catch (e) {
      if (_isNetworkError(e)) {
        throw AnalysisException(
          AnalysisFailureKind.offline,
          requestId: requestId,
          retryable: true,
          message: 'Không có kết nối mạng hoặc không kết nối được máy chủ.',
        );
      }
      throw AnalysisException(
        AnalysisFailureKind.unavailable,
        requestId: requestId,
        retryable: true,
        message: 'Trợ lý AI hiện chưa sẵn sàng.',
      );
    }
  }

  Map<String, dynamic> _decodeObject(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.trim().isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    throw const AnalysisException(
      AnalysisFailureKind.invalidOutput,
      message: 'Phản hồi máy chủ không đúng định dạng JSON.',
    );
  }

  AnalysisException _mapFunctionException(
    FunctionException e,
    String requestId,
  ) {
    Map<String, dynamic>? body;
    final details = e.details;
    if (details is Map) {
      body = Map<String, dynamic>.from(details);
    } else if (details is String && details.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map) body = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }

    final reqId = body?['request_id'] as String? ?? requestId;
    final errorObj = body?['error'] is Map
        ? Map<String, dynamic>.from(body!['error'] as Map)
        : null;
    final code = errorObj?['code'] as String?;

    return switch (code) {
      'invalid_input' => AnalysisException(
        AnalysisFailureKind.invalidInput,
        requestId: reqId,
        message: 'Nội dung gửi lên chưa hợp lệ. Hãy kiểm tra lại câu hỏi.',
      ),
      'unauthenticated' => AnalysisException(
        AnalysisFailureKind.unauthenticated,
        requestId: reqId,
        message: 'Cần đăng nhập lại để sử dụng trợ lý AI.',
      ),
      'request_conflict' => AnalysisException(
        AnalysisFailureKind.requestConflict,
        requestId: reqId,
        message: 'Nội dung đã thay đổi so với yêu cầu trước. Hãy thử lại.',
      ),
      'quota_exceeded' => AnalysisException(
        AnalysisFailureKind.quotaExceeded,
        requestId: reqId,
        message: 'Đã hết lượt AI dự phòng hôm nay (tính theo ngày UTC).',
      ),
      'invalid_output' => AnalysisException(
        AnalysisFailureKind.invalidOutput,
        requestId: reqId,
        retryable: true,
        message: 'Phản hồi AI chưa đúng định dạng. Bạn có thể thử lại.',
      ),
      'timeout' => AnalysisException(
        AnalysisFailureKind.timeout,
        requestId: reqId,
        retryable: true,
        message: 'Trợ lý AI phản hồi quá lâu. Vui lòng thử lại.',
      ),
      _ => AnalysisException(
        AnalysisFailureKind.unavailable,
        requestId: reqId,
        retryable: true,
        message:
            'Trợ lý AI tạm chưa sẵn sàng (có thể Edge Function ai-coach chưa được deploy).',
      ),
    };
  }
}
