import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/on_device_grammar_detector.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../ocr/data/method_channel_speech_repository.dart';
import '../../ocr/domain/ocr_draft.dart';
import '../../ocr/domain/speech_draft.dart';

class WritingPracticeScreen extends StatefulWidget {
  const WritingPracticeScreen({super.key, this.voice = false});
  final bool voice;
  @override
  State<WritingPracticeScreen> createState() => _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends State<WritingPracticeScreen> {
  final input = TextEditingController();
  bool hint = false;
  bool confirmed = false;
  bool reference = false;
  bool listening = false;
  SpeechDraft? speechDraft;
  String? speechWarning;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    if (confirmed) return;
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
    if (confirmed || listening) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      listening = true;
      speechWarning = null;
    });
    ListenJapaneseSpeech useCase;
    try {
      useCase = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(listenJapaneseSpeechProvider);
    } catch (_) {
      useCase = ListenJapaneseSpeech(MethodChannelSpeechRepository());
    }
    try {
      final draft = await useCase(
        prompt: 'Hãy nói câu với 〜たことがある (ví dụ: 富士山に登ったことがあります)...',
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
    final tones = BunlyTones.of(context);
    final charCount = input.text.trim().runes.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(voice ? 'Nói tiếng Nhật' : 'Dịch Việt → Nhật'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: LearningPage(
            storageKey: voice ? 'voice-preview' : 'translation-preview',
            children: [
              if (voice)
                _VoiceContextCard(colors: colors, tones: tones)
              else
                _TranslationContextCard(colors: colors, tones: tones),
              const SizedBox(height: 16),
              if (voice) ...[
                _VoiceRecorderCard(
                  listening: listening,
                  confirmed: confirmed,
                  draft: speechDraft,
                  warning: speechWarning,
                  onListen: _listenJapaneseSpeech,
                  onSelectAlternative: confirmed
                      ? null
                      : (alt) => setState(() {
                          input.text = alt;
                          input.selection = TextSelection.collapsed(
                            offset: alt.length,
                          );
                        }),
                  colors: colors,
                  tones: tones,
                ),
                const SizedBox(height: 14),
              ],
              LearningSection(
                children: [
                  Text(
                    voice
                        ? (confirmed
                              ? 'Câu đã xác nhận'
                              : speechDraft == null
                              ? 'Nhập câu tiếng Nhật'
                              : 'Rà lại và sửa bản chép')
                        : 'Bản dịch của bạn',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 20,
                        color: colors.tertiary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Rời màn sẽ mất bản nháp',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: colors.tertiary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: input,
                    readOnly: confirmed,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 2000,
                    style: const TextStyle(fontSize: 20, height: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Nhập tiếng Nhật…',
                      counterText: '',
                      filled: true,
                      fillColor: colors.surfaceContainerLow,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Không lưu lịch sử hoặc sổ lỗi',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                      Text(
                        '$charCount / 2.000 ký tự',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                  if (!confirmed) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Chèn nhanh',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final token in ['。', 'は', 'に', 'へ', 'を'])
                          ActionChip(
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            label: Text(
                              token,
                              style: const TextStyle(fontSize: 20, height: 1.5),
                            ),
                            onPressed: () => _insertToken(token),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      button: true,
                      expanded: hint,
                      child: InkWell(
                        onTap: () => setState(() => hint = !hint),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.lightbulb_outline,
                                color: colors.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hint
                                      ? 'Ẩn gợi ý cấu trúc'
                                      : 'Xem gợi ý cấu trúc',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                hint ? Icons.expand_less : Icons.expand_more,
                                color: colors.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (hint) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: tones.subtleBorder.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        voice
                            ? '“Fuji-san ni nobotta koto ga arimasu ka?”\nDùng 富士山に + 登った (thể た) + ことがあります。'
                            : 'Động từ thể た + ことがある / ことがあります. Dùng để nói về trải nghiệm đã qua.',
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              if (!confirmed)
                FilledButton.icon(
                  onPressed: input.text.trim().isEmpty
                      ? null
                      : () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() => confirmed = true);
                        },
                  icon: const Icon(Icons.check),
                  label: const Text('Xác nhận văn bản'),
                )
              else ...[
                LearningNotice(
                  title: 'Đã xác nhận văn bản',
                  icon: Icons.verified_user_outlined,
                  color: tones.statusLearningBg,
                  accentColor: tones.statusLearningFg,
                  message: voice
                      ? 'Máy sẽ kiểm tra cấu trúc trong văn bản. Bài này không chấm phát âm.'
                      : 'Bạn có thể tự đối chiếu với câu mẫu trên máy. Bài dịch không được chấm tự động.',
                ),
                const SizedBox(height: 14),
                if (!reference)
                  FilledButton.icon(
                    onPressed: () => setState(() => reference = true),
                    icon: const Icon(Icons.compare_arrows),
                    label: const Text('Đối chiếu câu tham khảo'),
                  ),
                if (reference) ...[
                  _FeedbackComparisonSection(
                    voice: voice,
                    userAnswer: input.text.trim(),
                    colors: colors,
                    tones: tones,
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    confirmed = false;
                    reference = false;
                  }),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Tự sửa và thử lại'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TranslationContextCard extends StatelessWidget {
  const _TranslationContextCard({required this.colors, required this.tones});

  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _MetaBadge(
        label: 'Bài mẫu · N4',
        bg: tones.primaryFixed,
        fg: tones.onPrimaryFixed,
      ),
      const SizedBox(height: 12),
      Text(
        '“Tôi đã từng đi Nhật.”',
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        'Kể với bạn bè về một trải nghiệm đã qua.',
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      Text('Mẫu cần dùng', style: Theme.of(context).textTheme.labelMedium),
      Text(
        '〜たことがある',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 24,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: colors.primary,
        ),
      ),
      Text(
        'Tự đối chiếu với câu mẫu trên máy.',
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
      ),
    ],
  );
}

class _VoiceContextCard extends StatelessWidget {
  const _VoiceContextCard({required this.colors, required this.tones});

  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _MetaBadge(
        label: 'Bài mẫu · N4',
        bg: tones.primaryFixed,
        fg: tones.onPrimaryFixed,
      ),
      const SizedBox(height: 12),
      Text(
        'Kể rằng bạn đã từng leo núi Phú Sĩ',
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        '〜たことがある',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: colors.primary,
          fontSize: 24,
          height: 1.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        '富士山 (ふじさん) · 登る (のぼる)',
        style: TextStyle(fontSize: 20, height: 1.5),
      ),
      Text(
        'Núi Phú Sĩ · Leo núi',
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      const Text(
        'Máy kiểm tra cấu trúc câu trong văn bản, không chấm phát âm.',
      ),
    ],
  );
}

class _VoiceRecorderCard extends StatelessWidget {
  const _VoiceRecorderCard({
    required this.listening,
    required this.confirmed,
    required this.draft,
    required this.warning,
    required this.onListen,
    required this.onSelectAlternative,
    required this.colors,
    required this.tones,
  });

  final bool listening;
  final bool confirmed;
  final SpeechDraft? draft;
  final String? warning;
  final VoidCallback onListen;
  final ValueChanged<String>? onSelectAlternative;
  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) {
    final conf = draft?.confidence;
    final tier = draft?.confidenceTier ?? OcrConfidenceTier.unknown;

    return LearningSection(
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            listening
                ? 'Đang nghe…'
                : warning != null
                ? 'Chưa nhận được câu mới'
                : confirmed
                ? 'Đã xác nhận'
                : draft != null
                ? 'Đã nhận câu · Bạn có thể sửa bên dưới'
                : 'Sẵn sàng · Bạn cũng có thể gõ câu',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          key: const ValueKey('practice-voice-mic-button'),
          onPressed: confirmed || listening ? null : onListen,
          icon: listening
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.mic, size: 18),
          label: Text(
            listening
                ? 'Đang nghe…'
                : draft == null
                ? 'Nói tiếng Nhật'
                : 'Nói lại',
            textAlign: TextAlign.center,
          ),
        ),
        if (warning != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              warning!,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onErrorContainer),
            ),
          ),
        ],
        if (draft != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MetaBadge(
                label: conf != null
                    ? 'Độ tin cậy: ${ocrConfidenceLabel(tier)} (${(conf * 100).round()}%)'
                    : 'Thiết bị không cung cấp độ tin cậy',
                bg: tones.primaryFixed,
                fg: tones.onPrimaryFixed,
              ),
            ],
          ),
          if (draft!.alternatives.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Chọn cách viết khác',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final alt in draft!.alternatives)
                  ActionChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    label: Text(
                      alt,
                      style: const TextStyle(fontSize: 20, height: 1.5),
                    ),
                    onPressed: onSelectAlternative == null
                        ? null
                        : () => onSelectAlternative!(alt),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

class _FeedbackComparisonSection extends StatelessWidget {
  const _FeedbackComparisonSection({
    required this.voice,
    required this.userAnswer,
    required this.colors,
    required this.tones,
  });

  final bool voice;
  final String userAnswer;
  final ColorScheme colors;
  final BunlyTones tones;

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
    final detection = voice
        ? const OnDeviceGrammarDetector().detect(userAnswer, [_targetPoint])
        : null;
    final targetMatch = detection != null && detection.matches.isNotEmpty
        ? detection.matches.first
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LearningSection(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Bài làm của bạn',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _MetaBadge(
                  label: voice
                      ? (targetMatch != null
                            ? 'Khớp 〜たことがある'
                            : 'Chưa thấy 〜たことがある')
                      : 'Chưa chấm tự động',
                  bg: voice && targetMatch != null
                      ? tones.primaryFixed
                      : colors.surfaceContainer,
                  fg: voice && targetMatch != null
                      ? tones.onPrimaryFixed
                      : colors.secondary,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                userAnswer,
                style: const TextStyle(
                  fontSize: 20,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (voice) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: targetMatch != null
                      ? tones.primaryFixed.withValues(alpha: 0.45)
                      : colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      targetMatch != null
                          ? Icons.verified_outlined
                          : Icons.info_outline,
                      size: 16,
                      color: targetMatch != null
                          ? tones.onPrimaryFixed
                          : colors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        targetMatch != null
                            ? 'Máy đã tìm thấy cấu trúc 〜たことがある${targetMatch.span != null ? ' trong 「${targetMatch.span!.text}」' : ''}.'
                            : 'Máy chưa tìm thấy cấu trúc 〜たことがある trong câu đã xác nhận. Hãy đối chiếu với câu mẫu.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: targetMatch != null
                              ? tones.onPrimaryFixed
                              : colors.onSurfaceVariant,
                          fontWeight: targetMatch != null
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        LearningSection(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Câu tham khảo',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                _MetaBadge(
                  label: '3 tiêu chí mẫu',
                  bg: colors.secondaryContainer,
                  fg: colors.onSecondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _CriterionCard(
              indexLabel: '1. Truyền đạt đúng ý',
              badge: 'Tiêu chí đối chiếu',
              body: voice
                  ? 'Thể hiện rõ bạn đã từng leo núi Phú Sĩ trong quá khứ.'
                  : 'Thể hiện trải nghiệm đã từng đi Nhật ít nhất một lần, không phải thói quen lặp lại.',
              colors: colors,
            ),
            const SizedBox(height: 8),
            _CriterionCard(
              indexLabel: '2. Ngữ pháp mục tiêu',
              badge: 'V-た + ことがある',
              body: voice
                  ? 'Chia động từ 登る → 登った (thể た), sau đó ghép ことがあります.'
                  : 'Dùng thể quá khứ ngắn 行く → 行った trước ことがあります, tránh dùng thể từ điển.',
              colors: colors,
            ),
            const SizedBox(height: 8),
            _CriterionCard(
              indexLabel: '3. Độ tự nhiên',
              badge: 'Giao tiếp thân thiện',
              body:
                  'Mức lịch sự 〜ます phù hợp với ngữ cảnh trò chuyện cùng bạn bè và đồng nghiệp.',
              colors: colors,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border(
                  left: BorderSide(color: colors.primary, width: 3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GỢI Ý CÂU THAM KHẢO',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    voice
                        ? '富士山に登ったことがあります。'
                        : '日本に行ったことがあります。\n日本へ行ったことがあります。',
                    style: const TextStyle(
                      fontSize: 21,
                      height: 1.75,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    voice
                        ? '“Tôi đã từng leo núi Phú Sĩ.”'
                        : '“Tôi đã từng đi Nhật Bản.” · Có thể dùng trợ từ 「に」 (điểm đến) hoặc 「へ」 (phương hướng).',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Câu mẫu có sẵn trên máy để bạn tự đối chiếu. Có thể có cách diễn đạt khác phù hợp.',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );
  }
}

class _CriterionCard extends StatelessWidget {
  const _CriterionCard({
    required this.indexLabel,
    required this.badge,
    required this.body,
    required this.colors,
  });

  final String indexLabel;
  final String badge;
  final String body;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              indexLabel,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            _MetaBadge(
              label: badge,
              bg: colors.surfaceContainerHigh,
              fg: colors.secondary,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          body,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    ),
  );
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
    ),
  );
}
