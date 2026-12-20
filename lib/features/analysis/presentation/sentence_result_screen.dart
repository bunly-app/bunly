import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../grammar/presentation/grammar_detail_screen.dart';
import '../../learning/domain/note.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../practice/presentation/practice_screen.dart';
import '../domain/grammar_analysis.dart';
import '../domain/sentence_preview.dart';

class SentenceResultScreen extends ConsumerStatefulWidget {
  const SentenceResultScreen({
    super.key,
    this.result,
    this.analysis,
    this.sourceIsOcr = false,
  }) : assert(result != null || analysis != null);

  final SentencePreview? result;
  final GrammarAnalysisResult? analysis;
  final bool sourceIsOcr;

  @override
  ConsumerState<SentenceResultScreen> createState() =>
      _SentenceResultScreenState();
}

class _SentenceResultScreenState extends ConsumerState<SentenceResultScreen> {
  final noteId = const Uuid().v4();
  bool saved = false;
  int selectedNoteGrammarIndex = 0;

  bool get isAiResult => widget.analysis != null;

  String get confirmedText => widget.analysis?.text ?? widget.result!.text;

  List<
    ({
      GrammarPoint point,
      AnalysisUtf16Span? span,
      int? confidencePercent,
      OnDeviceMatchSource? matchSource,
    })
  >
  get matchedEntries {
    final ai = widget.analysis;
    if (ai != null) {
      return [
        for (final match in ai.matches)
          if (match.point != null)
            (
              point: match.point!,
              span: match.span,
              confidencePercent: null,
              matchSource: null,
            ),
      ];
    }
    final preview = widget.result!;
    if (preview.onDeviceMatches.isNotEmpty) {
      return [
        for (final match in preview.onDeviceMatches)
          (
            point: match.point,
            span: match.span,
            confidencePercent: match.confidencePercent,
            matchSource: match.source,
          ),
      ];
    }
    return [
      for (final point in preview.matches)
        (point: point, span: null, confidencePercent: null, matchSource: null),
    ];
  }

  List<GrammarPoint> get matchedPoints => [
    for (final entry in matchedEntries) entry.point,
  ];

  Future<void> saveSentence() async {
    if (saved || matchedPoints.isEmpty) return;
    final idx = selectedNoteGrammarIndex.clamp(0, matchedPoints.length - 1);
    final point = matchedPoints[idx];
    final ok = await ref
        .read(noteControllerProvider.notifier)
        .save(
          Note(
            id: noteId,
            grammarId: point.id,
            content: confirmedText,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    if (mounted && ok) setState(() => saved = true);
  }

  List<InlineSpan> _buildHighlightedTextSpans(
    String text,
    ColorScheme colors,
    BunlyTones tones,
  ) {
    final spans = <AnalysisUtf16Span>[];
    for (final entry in matchedEntries) {
      final span = entry.span;
      if (span == null) continue;
      final validated = validateSpanOnText(
        text,
        startUtf16: span.startUtf16,
        endUtf16: span.endUtf16,
        spanText: span.text,
      );
      if (validated != null) {
        spans.add(validated);
      }
    }
    if (spans.isEmpty) return [TextSpan(text: text)];

    spans.sort((a, b) {
      final startCmp = a.startUtf16.compareTo(b.startUtf16);
      if (startCmp != 0) return startCmp;
      return b.endUtf16.compareTo(a.endUtf16);
    });

    final result = <InlineSpan>[];
    var cursor = 0;
    for (final span in spans) {
      if (span.startUtf16 < cursor) continue;
      if (span.startUtf16 > cursor) {
        result.add(TextSpan(text: text.substring(cursor, span.startUtf16)));
      }
      result.add(
        TextSpan(
          text: text.substring(span.startUtf16, span.endUtf16),
          style: TextStyle(
            backgroundColor: tones.primaryFixed,
            color: tones.onPrimaryFixed,
            fontWeight: FontWeight.w800,
            decoration: TextDecoration.underline,
            decorationColor: colors.primary,
          ),
        ),
      );
      cursor = span.endUtf16;
    }
    if (cursor < text.length) {
      result.add(TextSpan(text: text.substring(cursor)));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final action = ref.watch(noteControllerProvider);
    final learningMutation = ref.watch(learningControllerProvider);
    final summary = ref.watch(learningSummaryProvider);
    final savedIds = summary.valueOrNull?.saved ?? const <String>{};
    final entries = matchedEntries;
    final points = [for (final entry in entries) entry.point];
    final ai = widget.analysis;
    final text = confirmedText;
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);

    final type = Theme.of(context).textTheme;
    final caption = type.labelMedium?.copyWith(color: colors.onSurfaceVariant);
    final source = ai == null
        ? 'Gợi ý trên máy · Chưa qua AI cloud'
        : ai.remainingQuota != null
        ? 'Phân tích AI · Còn ${ai.remainingQuota} lượt'
        : 'Phân tích AI';
    final origin = isAiResult
        ? (widget.sourceIsOcr
              ? 'Câu đã xác nhận từ OCR'
              : 'Câu bạn đã xác nhận')
        : widget.sourceIsOcr
        ? 'OCR + Nhận diện trên máy'
        : 'Kết quả đối chiếu cục bộ';
    final sourceInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source, style: caption?.copyWith(fontWeight: FontWeight.w600)),
        if (ai != null && ai.isHybridEdgeCloud)
          Text(
            'Máy lọc ${ai.onDeviceCandidatesCount} mẫu trước khi AI xác nhận.',
            style: caption,
          ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Kết quả')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: LearningPage(
            storageKey: 'sentence-result',
            children: [
              Text(
                origin,
                style: caption?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SelectableText.rich(
                TextSpan(
                  children: _buildHighlightedTextSpans(text, colors, tones),
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (points.isEmpty)
                LearningSection(
                  children: [
                    const Icon(Icons.search_off_outlined, size: 32),
                    const SizedBox(height: 12),
                    Text(
                      'Chưa tìm thấy mẫu trong kho',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    if (!isAiResult)
                      const Text(
                        'Chưa có ví dụ trùng trong kho hiện tại.',
                        textAlign: TextAlign.center,
                      ),
                    const Text(
                      'Bạn có thể quay lại để sửa câu hoặc mở Tra cứu để tìm mẫu thủ công.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    sourceInfo,
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.of(context).popUntil((r) => r.isFirst),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text(
                        'Về màn hình chính để tra cứu',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
              else ...[
                for (var i = 0; i < entries.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final entry = entries[i];
                      final point = entry.point;
                      final validatedSpan = entry.span == null
                          ? null
                          : validateSpanOnText(
                              text,
                              startUtf16: entry.span!.startUtf16,
                              endUtf16: entry.span!.endUtf16,
                              spanText: entry.span!.text,
                            );
                      final isPointSaved = savedIds.contains(point.id);
                      return LearningSection(
                        children: [
                          if (points.length > 1)
                            Text(
                              'Mẫu ${i + 1} / ${points.length}',
                              style: caption,
                            ),
                          Semantics(
                            header: true,
                            child: Text(
                              '${point.level} · ${point.pattern}',
                              style: type.titleLarge?.copyWith(
                                fontSize: 24,
                                height: 1.5,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            point.meaning,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          if (validatedSpan != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Đoạn khớp trong câu: 「${validatedSpan.text}」',
                              style: type.bodyLarge?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text('Công thức', style: caption),
                          Text(
                            point.formula,
                            style: type.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          sourceInfo,
                          if (entry.confidencePercent != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              key: ValueKey('ondevice-confidence-${point.id}'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.secondaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Độ khớp trên máy · ${entry.confidencePercent}%',
                                    style: type.bodyLarge?.copyWith(
                                      color: colors.onSecondaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Con số này cho biết mức khớp với mẫu trong kho. Đây không phải điểm bài làm.',
                                    style: type.labelMedium?.copyWith(
                                      color: colors.onSecondaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => GrammarDetailScreen(
                                  point: point,
                                  sourceSentence: text,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text(
                              'Xem chi tiết mẫu và ví dụ',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (summary.hasValue && !summary.hasError)
                                OutlinedButton.icon(
                                  onPressed: learningMutation.isLoading
                                      ? null
                                      : () => ref
                                            .read(
                                              learningControllerProvider
                                                  .notifier,
                                            )
                                            .perform(
                                              (u) => u.setSaved(
                                                point.id,
                                                !isPointSaved,
                                              ),
                                            ),
                                  icon: Icon(
                                    isPointSaved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                  ),
                                  label: Text(
                                    isPointSaved ? 'Đã lưu mẫu' : 'Lưu mẫu',
                                    semanticsLabel: isPointSaved
                                        ? 'Bỏ lưu mẫu ${point.pattern}'
                                        : 'Lưu mẫu ${point.pattern}',
                                  ),
                                ),
                              OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PracticeSetupScreen(
                                      initialGrammarId: point.id,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.fitness_center),
                                label: const Text('Luyện tập mẫu này'),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
                if (points.length > 1) ...[
                  Text(
                    'Chọn mẫu để gắn ghi chú',
                    style: type.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < points.length; i++)
                        ChoiceChip(
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          label: Text(
                            points[i].pattern,
                            style: const TextStyle(fontSize: 20, height: 1.5),
                          ),
                          selected: selectedNoteGrammarIndex == i,
                          onSelected: saved
                              ? null
                              : (_) => setState(
                                  () => selectedNoteGrammarIndex = i,
                                ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (action.hasError)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Chưa lưu được câu. Hãy thử lại.',
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: saved || action.isLoading ? null : saveSentence,
                  icon: Icon(
                    saved ? Icons.check_circle : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    saved
                        ? 'Đã lưu câu làm ghi chú trên thiết bị'
                        : 'Lưu câu làm ghi chú',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ghi chú gắn với mẫu ${points[selectedNoteGrammarIndex.clamp(0, points.length - 1)].pattern}. Xem lại trong Sổ học → Ghi chú.',
                  style: caption,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
