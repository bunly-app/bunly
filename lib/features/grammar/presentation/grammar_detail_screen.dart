import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/ai_coach.dart';
import '../../analysis/domain/grammar_analysis.dart';
import '../../learning/domain/note.dart';
import '../../learning/presentation/learning_controls.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../practice/presentation/practice_screen.dart';
import '../domain/grammar_point.dart';
import '../../practice/domain/tutor_units.dart';
import '../../practice/presentation/tutor_screen.dart';
import '../domain/study_examples.dart';
import '../../practice/presentation/ink_trip_screen.dart';

class GrammarDetailScreen extends ConsumerStatefulWidget {
  const GrammarDetailScreen({
    super.key,
    required this.point,
    this.sourceSentence,
    this.returnToJourney = false,
  });
  final bool returnToJourney;

  final GrammarPoint point;
  final String? sourceSentence;

  @override
  ConsumerState<GrammarDetailScreen> createState() =>
      _GrammarDetailScreenState();
}

class _GrammarDetailScreenState extends ConsumerState<GrammarDetailScreen> {
  // Manual QA: M2-MANUAL-05/10 in documents/development/M2-TEST-HANDOFF.md
  // covers real Japanese IME, long notes, keyboard resize and large text.
  final content = TextEditingController();
  String? editingId;
  String? noteMessage;

  @override
  void dispose() {
    content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.point;
    final hasTutor =
        findTutor(point.id, point.pattern) != null &&
        ref.watch(tutorLessonProvider) != null;
    final examples = studyExamples(point);
    final save = ref.watch(noteControllerProvider);
    final mutation = ref.watch(learningControllerProvider);
    final summary = ref.watch(learningSummaryProvider);
    final notes = ref.watch(notesProvider(point.id));
    final cachedQuestions =
        ref.watch(cachedQuestionsProvider).valueOrNull ?? const [];
    final hasCuratedPractice = cachedQuestions.any(
      (q) => q.grammarId == point.id,
    );
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết ngữ pháp')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            children: [
              if (hasTutor)
                TutorIntro(
                  unit: tutorById[point.id]!,
                  returnToJourney: widget.returnToJourney,
                )
              else
                LearningSection(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Ngữ pháp ${point.level}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        if (summary.hasValue &&
                            !summary.hasError &&
                            !summary.isLoading)
                          LearningStatusBadge(
                            status: summary.requireValue.statusOf(point.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      point.pattern,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 26,
                            height: 1.35,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      point.meaning,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (widget.sourceSentence != null) ...[
                LearningNotice(
                  title: 'Câu bạn đã xác nhận',
                  icon: Icons.push_pin_outlined,
                  color: colors.secondaryContainer,
                  accentColor: colors.onSecondaryContainer,
                  message: widget.sourceSentence!,
                ),
                const SizedBox(height: 16),
              ],
              if (hasTutor) ...[
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Cách dùng và ví dụ'),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(point.formula),
                      subtitle: Text(point.usage),
                    ),
                    for (final example in examples)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GrammarExamplePanel(example: example),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else ...[
                LearningSection(
                  children: [
                    Text(
                      'Cách dùng',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      point.formula,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      point.usage,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LearningSection(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.record_voice_over_outlined,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ví dụ minh họa (${examples.length})',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    if (examples.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text('Mẫu này chưa có ví dụ trong kho đã tải.'),
                      ),
                    for (final example in examples) ...[
                      const SizedBox(height: 12),
                      GrammarExamplePanel(example: example),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (const {
                '〜に・へ（方向）',
                '〜で（手段・道具）',
                '〜の〜',
              }.contains(point.pattern)) ...[
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const InkTripScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.gesture_rounded),
                  label: const Text('Vẽ trợ từ · Chuyến đi Phú Sĩ'),
                ),
                const SizedBox(height: 16),
              ],
              LearningControls(grammarId: point.id),
              if (hasCuratedPractice || point.pattern == '〜たことがある') ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PracticeSetupScreen(initialGrammarId: point.id),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Luyện tập mẫu này'),
                ),
              ],
              if (ref.watch(askGrammarCoachProvider) != null) ...[
                const SizedBox(height: 16),
                _GrammarAiCoachCard(point: point),
              ],
              const SizedBox(height: 16),
              LearningSection(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.edit_note_outlined,
                        size: 20,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ghi chú của bạn',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ghi chú được lưu trên thiết bị.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    enabled: !save.isLoading,
                    controller: content,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Nội dung ghi chú',
                    ),
                  ),
                  if (save.hasError) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        save.error is FormatException
                            ? (save.error as FormatException).message
                            : 'Chưa lưu được ghi chú. Hãy thử lại.',
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: save.isLoading
                        ? null
                        : () async {
                            final ok = await ref
                                .read(noteControllerProvider.notifier)
                                .save(
                                  Note(
                                    id: editingId ?? const Uuid().v4(),
                                    grammarId: point.id,
                                    content: content.text,
                                    updatedAt: DateTime.now().toUtc(),
                                  ),
                                );
                            if (ok && context.mounted) {
                              content.clear();
                              setState(() {
                                editingId = null;
                                noteMessage = 'Đã lưu trên thiết bị.';
                              });
                            }
                          },
                    child: Text(
                      save.isLoading
                          ? 'Đang lưu…'
                          : editingId == null
                          ? 'Lưu ghi chú'
                          : 'Lưu chỉnh sửa',
                    ),
                  ),
                  if (noteMessage != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 16,
                            color: colors.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              noteMessage!,
                              style: TextStyle(
                                color: colors.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (editingId != null) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: save.isLoading
                          ? null
                          : () => setState(() {
                              editingId = null;
                              content.clear();
                            }),
                      child: const Text('Hủy chỉnh sửa'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  notes.when(
                    data: (items) => Column(
                      children: [
                        for (final note in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: colors.surfaceContainerLow,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: tones.subtleBorder.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  14,
                                  6,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SelectableText(
                                      note.content,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(height: 1.5),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        IconButton(
                                          tooltip: 'Sửa ghi chú',
                                          icon: const Icon(Icons.edit_outlined),
                                          onPressed:
                                              save.isLoading ||
                                                  mutation.isLoading
                                              ? null
                                              : () => setState(() {
                                                  editingId = note.id;
                                                  content.text = note.content;
                                                }),
                                        ),
                                        IconButton(
                                          tooltip: 'Xóa ghi chú',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                          onPressed:
                                              save.isLoading ||
                                                  mutation.isLoading
                                              ? null
                                              : () async {
                                                  final confirmed =
                                                      await showDialog<bool>(
                                                        context: context,
                                                        builder: (context) => AlertDialog(
                                                          title: const Text(
                                                            'Xóa ghi chú?',
                                                          ),
                                                          content: const Text(
                                                            'Ghi chú sẽ bị xóa khỏi danh sách của bạn.',
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    context,
                                                                    false,
                                                                  ),
                                                              child: const Text(
                                                                'Hủy',
                                                              ),
                                                            ),
                                                            FilledButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    context,
                                                                    true,
                                                                  ),
                                                              child: const Text(
                                                                'Xóa',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                  if (confirmed == true &&
                                                      context.mounted) {
                                                    final deleted = await ref
                                                        .read(
                                                          learningControllerProvider
                                                              .notifier,
                                                        )
                                                        .perform(
                                                          (u) => u.deleteNote(
                                                            note.id,
                                                          ),
                                                        );
                                                    if (mounted &&
                                                        deleted &&
                                                        editingId == note.id) {
                                                      setState(() {
                                                        editingId = null;
                                                        content.clear();
                                                      });
                                                    }
                                                  }
                                                },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => const Text('Chưa đọc được ghi chú.'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GrammarAiCoachCard extends ConsumerStatefulWidget {
  const _GrammarAiCoachCard({required this.point});
  final GrammarPoint point;

  @override
  ConsumerState<_GrammarAiCoachCard> createState() =>
      _GrammarAiCoachCardState();
}

class _GrammarAiCoachCardState extends ConsumerState<_GrammarAiCoachCard> {
  static const _uuid = Uuid();
  static const _quickPrompts = [
    'Khác gì mẫu dễ nhầm?',
    'Thêm 2 ví dụ giao tiếp',
    'Lỗi hay gặp khi dùng mẫu này',
  ];

  final _input = TextEditingController();
  bool _loading = false;
  bool _savedNote = false;
  String? _error;
  GrammarQaResult? _result;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _ask(String question, {String learnerSentence = ''}) async {
    final useCase = ref.read(askGrammarCoachProvider);
    if (useCase == null || _loading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _savedNote = false;
    });
    try {
      final response = await useCase(
        requestId: _uuid.v4(),
        point: widget.point,
        questionVi: question,
        learnerSentence: learnerSentence,
      );
      if (!mounted) return;
      setState(() => _result = response);
    } on AnalysisException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message ?? 'Chưa thể hỏi trợ lý AI lúc này.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Chưa thể kết nối trợ lý AI lúc này.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitInput() async {
    final raw = _input.text.trim();
    if (raw.isEmpty) return;
    final hasJapanese = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff]').hasMatch(raw);
    if (hasJapanese) {
      await _ask(
        'Kiểm tra câu tiếng Nhật của mình có dùng đúng mẫu ${widget.point.pattern} không và giải thích chi tiết.',
        learnerSentence: raw,
      );
    } else {
      await _ask(raw);
    }
  }

  Future<void> _saveToNotes(GrammarQaResult qa) async {
    final parts = <String>[
      qa.answerVi,
      if (qa.examples.isNotEmpty)
        qa.examples.map((e) => '${e.japanese}\n${e.vietnamese}').join('\n\n'),
      if (qa.tipVi.isNotEmpty) 'Mẹo: ${qa.tipVi}',
    ];
    final combined = parts.join('\n\n').trim();
    final safeText = combined.length > 2000
        ? combined.substring(0, 2000)
        : combined;
    final ok = await ref
        .read(noteControllerProvider.notifier)
        .save(
          Note(
            id: _uuid.v4(),
            grammarId: widget.point.id,
            content: safeText,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    if (mounted && ok) setState(() => _savedNote = true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final type = Theme.of(context).textTheme;
    final qa = _result;

    return LearningSection(
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_outlined, size: 20, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đặt câu thử & Hỏi nhanh AI',
                style: type.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Chạm gợi ý nhanh hoặc nhập câu tiếng Nhật / câu hỏi về ${widget.point.pattern}.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final prompt in _quickPrompts)
              ActionChip(
                label: Text(prompt),
                onPressed: _loading ? null : () => _ask(prompt),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('grammar-ai-input'),
          controller: _input,
          enabled: !_loading,
          minLines: 1,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Gõ câu tiếng Nhật muốn kiểm tra hoặc câu hỏi',
            hintText: 'VD: 日本に行ったことがありますか。',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          key: const ValueKey('grammar-ai-submit'),
          onPressed: _loading || _input.text.trim().isEmpty
              ? null
              : _submitInput,
          icon: _loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_rounded),
          label: Text(_loading ? 'Đang trả lời…' : 'Hỏi AI'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _error!,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
        if (qa != null) ...[
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('grammar-ai-answer'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: tones.subtleBorder.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  qa.answerVi,
                  style: type.bodyMedium?.copyWith(height: 1.5),
                ),
                if (qa.examples.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Ví dụ minh họa',
                    style: type.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final ex in qa.examples) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(
                            ex.japanese,
                            style: type.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            ex.vietnamese,
                            style: type.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (qa.tipVi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tones.primaryFixed.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      'Mẹo ghi nhớ: ${qa.tipVi}',
                      style: type.bodySmall?.copyWith(
                        color: tones.onPrimaryFixed,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('grammar-ai-save-note'),
                  onPressed: _savedNote ? null : () => _saveToNotes(qa),
                  icon: Icon(
                    _savedNote
                        ? Icons.check_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    _savedNote ? 'Đã lưu vào ghi chú' : 'Lưu vào ghi chú',
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
