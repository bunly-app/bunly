import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../learning/domain/note.dart';
import '../../learning/presentation/learning_controls.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../practice/presentation/practice_screen.dart';
import '../domain/grammar_point.dart';

class GrammarDetailScreen extends ConsumerStatefulWidget {
  const GrammarDetailScreen({
    super.key,
    required this.point,
    this.sourceSentence,
  });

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
      // Bookmark and self-assessment share this controller at different scroll positions.
      bottomNavigationBar: mutation.hasError
          ? SafeArea(
              top: false,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  color: colors.errorContainer,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Chưa lưu được thay đổi. Hãy thử lại.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      point.pattern,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 8),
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
                          style: Theme.of(context).textTheme.labelMedium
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
                      summary.when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (data) {
                          final grammarId = point.id;
                          final action = mutation;
                          final isSaved = data.saved.contains(grammarId);
                          return Tooltip(
                            message:
                                '${isSaved ? 'Bỏ lưu mẫu' : 'Lưu mẫu'} ${point.pattern}',
                            child: OutlinedButton.icon(
                              onPressed: action.isLoading
                                  ? null
                                  : () => ref
                                        .read(
                                          learningControllerProvider.notifier,
                                        )
                                        .perform(
                                          (u) =>
                                              u.setSaved(grammarId, !isSaved),
                                        ),
                              icon: Icon(
                                isSaved
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                              ),
                              label: Text(isSaved ? 'Bỏ lưu mẫu' : 'Lưu mẫu'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    point.meaning,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (widget.sourceSentence != null) ...[
                    LearningSection(
                      color: colors.secondaryContainer,
                      children: [
                        Text(
                          'Câu bạn đã xác nhận',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: colors.onSecondaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.sourceSentence!,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                height: 1.5,
                                color: colors.onSecondaryContainer,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                  LearningSection(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_stories_outlined,
                            size: 20,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Công thức cấu trúc',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        point.formula,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Cách dùng',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        point.usage,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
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
                              'Ví dụ minh họa (${point.examples.length})',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      if (point.examples.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text(
                            'Mẫu này chưa có ví dụ trong kho đã tải.',
                          ),
                        ),
                      for (final example in point.examples) ...[
                        const SizedBox(height: 12),
                        GrammarExamplePanel(example: example),
                      ],
                    ],
                  ),
                  if (hasCuratedPractice || point.pattern == '〜たことがある') ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PracticeSetupScreen(initialGrammarId: point.id),
                        ),
                      ),
                      icon: const Icon(Icons.fitness_center),
                      label: const Text('Luyện tập mẫu này'),
                    ),
                  ],
                  const SizedBox(height: 24),
                  LearningControls(grammarId: point.id),
                ],
              ),
              const SizedBox(height: 24),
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
                  const SizedBox(height: 8),
                  Text(
                    'Ghi chú được lưu trên thiết bị. Ở chế độ kết nối, ứng dụng đồng bộ khi có mạng.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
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
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          save.error is FormatException
                              ? (save.error as FormatException).message
                              : 'Chưa lưu được ghi chú. Nội dung bạn nhập vẫn còn trong ô soạn.',
                          style: TextStyle(color: colors.onErrorContainer),
                        ),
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
                          : save.hasError && save.error is! FormatException
                          ? 'Thử lưu lại'
                          : editingId == null
                          ? 'Lưu ghi chú'
                          : 'Lưu chỉnh sửa',
                    ),
                  ),
                  if (noteMessage != null &&
                      !save.isLoading &&
                      !save.hasError &&
                      editingId == null) ...[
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
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                noteMessage!,
                                style: TextStyle(
                                  color: colors.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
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
                    skipLoadingOnRefresh: false,
                    data: (items) => Column(
                      children: [
                        for (final note in items)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Divider(height: 24, color: tones.subtleBorder),
                              Text(note.content),
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                children: [
                                  IconButton(
                                    tooltip: 'Sửa ghi chú',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed:
                                        save.isLoading || mutation.isLoading
                                        ? null
                                        : () => setState(() {
                                            editingId = note.id;
                                            content.text = note.content;
                                          }),
                                  ),
                                  IconButton(
                                    tooltip: 'Xóa ghi chú',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed:
                                        save.isLoading || mutation.isLoading
                                        ? null
                                        : () async {
                                            final confirmed = await showDialog<bool>(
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
                                                    child: const Text('Hủy'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          context,
                                                          true,
                                                        ),
                                                    child: const Text('Xóa'),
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
                                                    (u) =>
                                                        u.deleteNote(note.id),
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
                      ],
                    ),
                    loading: () => const LinearProgressIndicator(
                      semanticsLabel: 'Đang tải ghi chú',
                    ),
                    error: (_, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Chưa tải được danh sách ghi chú.',
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              ref.invalidate(notesProvider(point.id)),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Thử tải lại'),
                        ),
                      ],
                    ),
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
