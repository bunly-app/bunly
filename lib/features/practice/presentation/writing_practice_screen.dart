import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/ai_coach.dart';
import '../../analysis/domain/grammar_analysis.dart';
import '../../analysis/domain/on_device_grammar_detector.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../ocr/domain/ocr_draft.dart';
import '../../ocr/domain/speech_draft.dart';
import 'frog_coach.dart';

class WritingPracticeScreen extends ConsumerStatefulWidget {
  const WritingPracticeScreen({super.key, this.voice = false, this.point});
  final bool voice;
  final GrammarPoint? point;
  @override
  ConsumerState<WritingPracticeScreen> createState() =>
      _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends ConsumerState<WritingPracticeScreen> {
  static const _uuid = Uuid();
  static const GrammarPoint _defaultTargetPoint = GrammarPoint(
    id: '10000000-0000-0000-0000-000000000001',
    pattern: '〜たことがある',
    level: 'N4',
    category: 'experience',
    meaning: 'Đã từng làm việc gì',
    formula: 'Động từ thể た + ことがある',
    usage: 'Diễn tả trải nghiệm trong quá khứ.',
    examples: [],
  );

  final input = TextEditingController();
  bool hint = false;
  bool confirmed = false;
  final scroll = ScrollController();
  final inputFocus = FocusNode();
  bool listening = false;
  SpeechDraft? speechDraft;
  String? speechWarning;

  bool _evaluatingAi = false;
  WritingFeedbackResult? _aiFeedback;
  String? _aiError;

  GrammarPoint get _targetPoint => widget.point ?? _defaultTargetPoint;

  String get _promptText => widget.point != null
      ? 'Đặt câu diễn tả: ${widget.point!.meaning}'
      : (widget.voice
            ? 'Kể rằng bạn đã từng leo núi Phú Sĩ.'
            : 'Tôi đã từng đi Nhật.');

  String get _referenceSentence => widget.point != null
      ? (widget.point!.examples.firstOrNull?.japanese ?? '')
      : (widget.voice ? '富士山に登ったことがあります。' : '日本に行ったことがあります。');

  @override
  void dispose() {
    scroll.dispose();
    inputFocus.dispose();
    input.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    if (confirmed || listening) return;
    final selection = input.selection;
    final start = selection.isValid ? selection.start : input.text.length;
    final end = selection.isValid ? selection.end : input.text.length;
    input.value = TextEditingValue(
      text: input.text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() {});
  }

  Future<void> _listenJapaneseSpeech() async {
    if (confirmed ||
        listening ||
        !widget.voice ||
        !ref.read(localSpeechAvailableProvider)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      listening = true;
      speechWarning = null;
    });
    try {
      final draft = await ref.read(listenJapaneseSpeechProvider)(
        prompt: _promptText,
      );
      if (!mounted || draft == null) return;
      setState(() {
        input.text = draft.text;
        input.selection = TextSelection.collapsed(offset: draft.text.length);
        speechDraft = draft;
      });
    } on SpeechException catch (e) {
      if (mounted) {
        setState(() => speechWarning = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => speechWarning =
              'Chưa thể khởi động Micro nhận dạng giọng nói. Bạn vẫn có thể gõ câu tiếng Nhật bên dưới.',
        );
      }
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  Future<void> _evaluateWithAi() async {
    final useCase = ref.read(evaluateLearnerSentenceProvider);
    if (useCase == null || _evaluatingAi) return;
    setState(() {
      _evaluatingAi = true;
      _aiError = null;
    });
    try {
      final result = await useCase(
        requestId: _uuid.v4(),
        point: _targetPoint,
        promptVi: _promptText,
        learnerSentence: input.text.trim(),
        referenceJa: _referenceSentence,
        isVoice: widget.voice,
      );
      if (!mounted) return;
      setState(() => _aiFeedback = result);
    } on AnalysisException catch (e) {
      if (!mounted) return;
      setState(() => _aiError = e.message ?? 'Chưa thể chấm câu lúc này.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _aiError = 'Chưa thể chấm câu bằng AI lúc này.');
    } finally {
      if (mounted) setState(() => _evaluatingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final target = _targetPoint;
    final hasAiCoach = ref.watch(evaluateLearnerSentenceProvider) != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(voice ? 'Nói một câu' : 'Dịch Việt → Nhật'),
        actions: [if (!confirmed) const CoachAvatar()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: LearningPage(
              controller: scroll,
              storageKey: voice ? 'voice-preview' : 'translation-preview',
              children: [
                Text(
                  '${target.level} · ${target.pattern}',
                  style: type.labelLarge?.copyWith(color: colors.primary),
                ),
                const SizedBox(height: 10),
                Text(_promptText, style: type.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  widget.point != null
                      ? 'Hãy viết một câu tiếng Nhật lịch sự sử dụng mẫu ${target.pattern}.'
                      : voice
                      ? '富士山 (ふじさん) · 登る (のぼる)'
                      : 'Kể với một người mới quen bằng tiếng Nhật lịch sự.',
                  style: type.bodyLarge,
                ),
                const SizedBox(height: 20),
                if (!confirmed) ...[
                  if (voice && ref.watch(localSpeechAvailableProvider)) ...[
                    FilledButton.tonalIcon(
                      key: const ValueKey('practice-voice-mic-button'),
                      onPressed: listening ? null : _listenJapaneseSpeech,
                      icon: listening
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.mic_none_rounded),
                      label: Text(
                        listening
                            ? 'Đang nghe…'
                            : speechDraft == null
                            ? 'Nói tiếng Nhật'
                            : 'Nói lại',
                      ),
                    ),
                    if (speechWarning != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            speechWarning!,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ),
                    if (speechDraft?.confidence case final confidence?)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Độ tin cậy: ${ocrConfidenceLabel(speechDraft!.confidenceTier)} (${(confidence * 100).round()}%)',
                          style: type.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: input,
                    focusNode: inputFocus,
                    enabled: !listening,
                    minLines: 2,
                    maxLines: 6,
                    maxLength: 2000,
                    style: const TextStyle(fontSize: 20, height: 1.5),
                    decoration: InputDecoration(
                      labelText: voice
                          ? 'Kiểm tra câu vừa nói hoặc gõ lại'
                          : 'Bản dịch của bạn',
                      hintText: 'Nhập tiếng Nhật…',
                      fillColor: colors.surfaceContainerLowest,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  if (voice && speechDraft != null) ...[
                    for (final alt in speechDraft!.alternatives)
                      TextButton(
                        onPressed: listening
                            ? null
                            : () => setState(() {
                                input.value = TextEditingValue(
                                  text: alt,
                                  selection: TextSelection.collapsed(
                                    offset: alt.length,
                                  ),
                                );
                              }),
                        child: Text(alt),
                      ),
                    const SizedBox(height: 6),
                  ],
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final token in ['。', 'は', 'に', 'へ', 'を'])
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: listening
                              ? null
                              : () => _insertToken(token),
                          child: Text(token),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: listening || input.text.trim().isEmpty
                        ? null
                        : () {
                            inputFocus.unfocus();
                            scroll.jumpTo(0);
                            setState(() {
                              confirmed = true;
                              _aiFeedback = null;
                              _aiError = null;
                            });
                          },
                    icon: const Icon(Icons.compare_arrows_rounded),
                    label: const Text('Đối chiếu câu tham khảo'),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => setState(() => hint = !hint),
                    icon: const Icon(Icons.lightbulb_outline_rounded),
                    label: Text(hint ? 'Ẩn gợi ý' : 'Xem gợi ý cấu trúc'),
                  ),
                  if (hint) ...[
                    const SizedBox(height: 8),
                    LearningSection(
                      children: [
                        Text(target.formula, style: type.titleMedium),
                        const SizedBox(height: 8),
                        if (widget.point != null && target.examples.isNotEmpty)
                          Text(target.examples.first.japanese)
                        else
                          Text(voice ? '登る → 登った' : '行く → 行った'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Đối chiếu trên máy · Bản nháp mất khi rời bài.',
                    textAlign: TextAlign.center,
                    style: type.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ] else ...[
                  _FeedbackComparisonSection(
                    voice: voice,
                    userAnswer: input.text.trim(),
                    targetPoint: target,
                    referenceSentence: _referenceSentence,
                    isCustomPoint: widget.point != null,
                  ),
                  if (hasAiCoach) ...[
                    const SizedBox(height: 16),
                    _WritingAiFeedbackPanel(
                      voice: voice,
                      loading: _evaluatingAi,
                      feedback: _aiFeedback,
                      error: _aiError,
                      onEvaluate: _evaluateWithAi,
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      scroll.jumpTo(0);
                      setState(() {
                        confirmed = false;
                        _aiFeedback = null;
                        _aiError = null;
                      });
                      inputFocus.requestFocus();
                    },
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Tự sửa và thử lại'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text('Xong'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WritingAiFeedbackPanel extends StatelessWidget {
  const _WritingAiFeedbackPanel({
    required this.voice,
    required this.loading,
    required this.feedback,
    required this.error,
    required this.onEvaluate,
  });

  final bool voice;
  final bool loading;
  final WritingFeedbackResult? feedback;
  final String? error;
  final VoidCallback onEvaluate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final type = Theme.of(context).textTheme;
    final data = feedback;

    return LearningSection(
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_outlined, size: 20, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Góp ý chi tiết bằng AI',
                style: type.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          voice
              ? 'AI chỉ góp ý câu chữ từ bản ghi nhận giọng nói, không chấm phát âm.'
              : 'Nhận xét tách riêng về ý nghĩa, ngữ pháp mục tiêu và độ tự nhiên.',
          style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        if (data == null)
          FilledButton.tonalIcon(
            key: const ValueKey('writing-ai-evaluate-button'),
            onPressed: loading ? null : onEvaluate,
            icon: loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(
              loading ? 'Đang phân tích…' : 'Nhờ AI chấm & góp ý câu này',
            ),
          ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              error!,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
        if (data != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(
                label: data.meaningOk ? 'Ý nghĩa: Đạt' : 'Ý nghĩa: Cần chỉnh',
                positive: data.meaningOk,
              ),
              _StatusPill(
                label: data.grammarOk
                    ? 'Ngữ pháp: Đúng mẫu'
                    : 'Ngữ pháp: Chưa khớp',
                positive: data.grammarOk,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Độ tự nhiên: ${data.naturalnessLabel}',
                  style: type.labelSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            data.feedbackVi,
            style: type.bodyMedium?.copyWith(height: 1.5),
          ),
          if (data.issuesVi.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Điểm cần lưu ý',
              style: type.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final issue in data.issuesVi) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: colors.primary)),
                    Expanded(
                      child: SelectableText(
                        issue,
                        style: type.bodyMedium?.copyWith(height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          if (data.improvedSentenceJa.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tones.primaryFixed.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Câu gợi ý tự nhiên hơn',
                    style: type.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    data.improvedSentenceJa,
                    style: type.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (data.improvedNoteVi.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SelectableText(
                      data.improvedNoteVi,
                      style: type.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (data.remainingQuota != null) ...[
            const SizedBox(height: 8),
            Text(
              'Lượt AI dự phòng còn lại hôm nay: ${data.remainingQuota}',
              style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ],
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.positive});
  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: positive ? tones.primaryFixed : colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: positive ? tones.onPrimaryFixed : colors.onTertiaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FeedbackComparisonSection extends StatelessWidget {
  const _FeedbackComparisonSection({
    required this.voice,
    required this.userAnswer,
    required this.targetPoint,
    required this.referenceSentence,
    required this.isCustomPoint,
  });
  final bool voice;
  final String userAnswer;
  final GrammarPoint targetPoint;
  final String referenceSentence;
  final bool isCustomPoint;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final match = const OnDeviceGrammarDetector()
        .detect(userAnswer, [targetPoint])
        .matches
        .firstOrNull;
    return LearningSection(
      children: [
        FrogCoach(
          match == null
              ? 'Mình kiểm tra lại phần đuôi câu nhé!'
              : 'Tìm thấy mẫu rồi! Cùng so sánh ý nghĩa nhé.',
          tone: match == null ? CoachTone.hint : CoachTone.correct,
        ),
        const SizedBox(height: 10),
        Text('Câu của bạn', style: type.labelLarge),
        const SizedBox(height: 6),
        SelectableText(userAnswer, style: type.titleLarge),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            match == null
                ? 'Chưa thấy ${targetPoint.pattern}'
                : 'Khớp ${targetPoint.pattern}',
            style: type.labelLarge?.copyWith(
              color: match == null ? colors.onSurfaceVariant : colors.primary,
            ),
          ),
        ),
        if (match?.span case final span?) ...[
          const SizedBox(height: 4),
          Text('「${span.text}」', style: type.bodyLarge),
        ],
        if (referenceSentence.isNotEmpty) ...[
          const Divider(height: 28),
          Text('Câu tham khảo', style: type.labelLarge),
          const SizedBox(height: 6),
          SelectableText(referenceSentence, style: type.titleLarge),
        ],
        const SizedBox(height: 12),
        Text('Tự kiểm tra', style: type.titleMedium),
        const SizedBox(height: 8),
        if (isCustomPoint) ...[
          Text('1. Công thức: ${targetPoint.formula}'),
          const SizedBox(height: 6),
          Text('2. Ý nghĩa: ${targetPoint.meaning}'),
          if (targetPoint.usage.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('3. Lưu ý: ${targetPoint.usage}'),
          ],
        ] else ...[
          Text(
            voice
                ? '1. Bạn đã kể việc từng leo núi Phú Sĩ chưa?'
                : '1. Bạn đã kể việc từng đến Nhật chưa? Có thể dùng 日本へ thay cho 日本に.',
          ),
          const SizedBox(height: 6),
          Text(
            voice
                ? '2. Chia 登る thành 登った trước ことがあります。'
                : '2. Chia 行く thành 行った trước ことがあります。',
          ),
          const SizedBox(height: 6),
          const Text('3. Đuôi ます giữ giọng lịch sự với người mới quen.'),
        ],
        const SizedBox(height: 12),
        Text(
          'Bunly chỉ tìm mẫu ngữ pháp trên máy. Bạn tự so sánh ý nghĩa và cách diễn đạt.',
          style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
