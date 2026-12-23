import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../analysis/domain/on_device_grammar_detector.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../ocr/domain/ocr_draft.dart';
import '../../ocr/domain/speech_draft.dart';
import 'frog_coach.dart';

class WritingPracticeScreen extends ConsumerStatefulWidget {
  const WritingPracticeScreen({super.key, this.voice = false});
  final bool voice;
  @override
  ConsumerState<WritingPracticeScreen> createState() =>
      _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends ConsumerState<WritingPracticeScreen> {
  final input = TextEditingController();
  bool hint = false;
  bool confirmed = false;
  final scroll = ScrollController();
  final inputFocus = FocusNode();
  bool listening = false;
  SpeechDraft? speechDraft;
  String? speechWarning;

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
        prompt: 'Hãy kể rằng bạn đã từng leo núi Phú Sĩ.',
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

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;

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
                  'N4 · 〜たことがある',
                  style: type.labelLarge?.copyWith(color: colors.primary),
                ),
                const SizedBox(height: 10),
                Text(
                  voice
                      ? 'Kể rằng bạn đã từng leo núi Phú Sĩ.'
                      : 'Tôi đã từng đi Nhật.',
                  style: type.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  voice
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
                            setState(() => confirmed = true);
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
                        Text(
                          'Động từ thể た + ことがあります。',
                          style: type.titleMedium,
                        ),
                        const SizedBox(height: 8),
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
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      scroll.jumpTo(0);
                      setState(() => confirmed = false);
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

class _FeedbackComparisonSection extends StatelessWidget {
  const _FeedbackComparisonSection({
    required this.voice,
    required this.userAnswer,
  });
  final bool voice;
  final String userAnswer;

  static const GrammarPoint _targetPoint = GrammarPoint(
    id: '10000000-0000-0000-0000-000000000001',
    pattern: '〜たことがある',
    level: 'N4',
    category: 'experience',
    meaning: 'Đã từng làm việc gì',
    formula: 'Động từ thể た + ことがある',
    usage: 'Diễn tả trải nghiệm trong quá khứ.',
    examples: [],
  );

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final match = const OnDeviceGrammarDetector()
        .detect(userAnswer, [_targetPoint])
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
            match == null ? 'Chưa thấy 〜たことがある' : 'Khớp 〜たことがある',
            style: type.labelLarge?.copyWith(
              color: match == null ? colors.onSurfaceVariant : colors.primary,
            ),
          ),
        ),
        if (match?.span case final span?) ...[
          const SizedBox(height: 4),
          Text('「${span.text}」', style: type.bodyLarge),
        ],
        const Divider(height: 28),
        Text('Câu tham khảo', style: type.labelLarge),
        const SizedBox(height: 6),
        SelectableText(
          voice ? '富士山に登ったことがあります。' : '日本に行ったことがあります。',
          style: type.titleLarge,
        ),
        const SizedBox(height: 12),
        Text('Tự kiểm tra', style: type.titleMedium),
        const SizedBox(height: 8),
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
        const SizedBox(height: 12),
        Text(
          'Bunly chỉ tìm mẫu ngữ pháp. Bạn tự so sánh ý nghĩa và cách diễn đạt.',
          style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
