import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../practice/presentation/practice_screen.dart';
import '../data/local_learning_repository.dart';
import '../domain/note.dart';
import '../domain/personal_repository.dart';
import 'learning_widgets.dart';

class NotebookScreen extends ConsumerStatefulWidget {
  const NotebookScreen({
    super.key,
    required this.onBrowse,
    this.scrollController,
  });

  final VoidCallback onBrowse;
  final ScrollController? scrollController;

  @override
  ConsumerState<NotebookScreen> createState() => _NotebookScreenState();
}

enum _Resolution {
  saving,
  saved,
  failed,
  review;

  bool get locked => this == saving || this == saved;
}

class _NotebookScreenState extends ConsumerState<NotebookScreen> {
  bool showNotes = false;
  String subFilter = 'Tất cả';

  // Switching notebook tabs rebuilds the cards, so keep locks on the screen.
  final _resolutions = <String, _Resolution>{};
  int _session = 0;

  NoteConflict? _currentConflict(String id) => ref
      .read(noteConflictsProvider)
      .asData
      ?.value
      .where((conflict) => conflict.noteId == id)
      .firstOrNull;

  Future<void> _resolve(NoteConflict shown, bool keepLocal, int session) async {
    final id = shown.noteId;
    if (!mounted || session != _session || _resolutions[id]?.locked == true) {
      return;
    }
    final current = _currentConflict(id);
    if (current == null) return;
    if (!shown.sameVersion(current)) {
      setState(() => _resolutions[id] = _Resolution.review);
      return;
    }
    final repo = ref.read(learningRepositoryProvider);
    if (repo is! LocalLearningRepository) return;
    setState(() => _resolutions[id] = _Resolution.saving);
    var result = _Resolution.saved;
    try {
      final sync = ref.read(learningSyncProvider);
      if (!keepLocal && ref.read(configProvider).connected) {
        if (sync == null) throw StateError('Session unavailable');
        if (!await sync.verifyNoteChoice(shown)) result = _Resolution.review;
        if (!mounted || session != _session) return;
      }
      if (result == _Resolution.saved) {
        await repo.resolveNoteConflict(
          id,
          keepLocal: keepLocal,
          expected: shown,
        );
      }
    } catch (_) {
      result = _Resolution.failed;
    }
    if (!mounted || session != _session) return;
    final latest = _currentConflict(id);
    setState(() {
      if (latest == null) {
        _resolutions.remove(id);
      } else if (!shown.sameVersion(latest)) {
        _resolutions[id] = _Resolution.review;
      } else {
        // Keep a successful choice locked until Drift removes the conflict.
        _resolutions[id] = result;
      }
    });
    if (result == _Resolution.saved && keepLocal) {
      // SyncBanner handles pending writes and retries separately from saving.
      final sync = ref.read(learningSyncProvider);
      if (sync != null) {
        unawaited(sync.run().catchError((_) {}));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(learningOverviewProvider);
    final notes = ref.watch(notebookNotesProvider);
    final conflictState = ref.watch(noteConflictsProvider);
    final conflicts = conflictState.asData?.value ?? const <NoteConflict>[];
    ref.listen(userProvider.select((user) => user.valueOrNull?.id), (_, _) {
      _session++;
      _resolutions.clear();
    });
    final session = _session;
    ref.listen(noteConflictsProvider, (previous, next) {
      final updated = next.asData?.value;
      if (updated == null) return;
      final byId = {for (final item in updated) item.noteId: item};
      for (final old in previous?.asData?.value ?? const <NoteConflict>[]) {
        if (_resolutions[old.noteId] == _Resolution.saving) continue;
        final current = byId[old.noteId];
        if (current == null) {
          _resolutions.remove(old.noteId);
        } else if (!old.sameVersion(current)) {
          _resolutions[old.noteId] = _Resolution.review;
        }
      }
    });
    final pending = ref.watch(pendingSyncProvider);
    final isConnected = ref.watch(configProvider).connected;
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);

    return overview.when(
      loading: () => _NotebookSkeleton(
        controller: widget.scrollController,
        colors: colors,
        tones: tones,
      ),
      error: (_, _) => LearningError(
        message: 'Chưa đọc được sổ học.',
        onRetry: () {
          ref.invalidate(catalogProvider);
          ref.invalidate(learningSummaryProvider);
        },
      ),
      data: (data) {
        final loadedNotes =
            notes.hasValue && !notes.hasError && !notes.isLoading
            ? notes.requireValue
            : null;
        final notesByGrammar = <String, List<Note>>{};
        if (loadedNotes != null) {
          for (final note in loadedNotes) {
            notesByGrammar.putIfAbsent(note.grammarId, () => []).add(note);
          }
        }
        final pointById = <String, GrammarPoint>{
          for (final point in data.points) point.id: point,
        };

        final type = Theme.of(context).textTheme;
        final needsReview = data.saved
            .where((p) => data.summary.statusOf(p.id) == LearningStatus.review)
            .length;
        final header = <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Sổ học',
                  style: type.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _BannerStatPill(
                icon: isConnected
                    ? Icons.sync_outlined
                    : Icons.phone_android_outlined,
                label: !isConnected
                    ? 'Bản demo · Lưu trên thiết bị'
                    : pending.hasError
                    ? 'Chưa đọc được hàng đợi đồng bộ'
                    : pending.isLoading
                    ? 'Đang kiểm tra đồng bộ…'
                    : pending.requireValue > 0
                    ? 'Đang chờ đồng bộ (${pending.requireValue})'
                    : conflictState.hasError
                    ? 'Chưa đọc được xung đột'
                    : conflictState.isLoading
                    ? 'Đang kiểm tra xung đột…'
                    : conflicts.isNotEmpty
                    ? 'Cần xử lý xung đột (${conflicts.length})'
                    : 'Không có mục chờ',
                colors: colors,
              ),
            ],
          ),
          if (conflictState.hasError) ...[
            const SizedBox(height: 8),
            Text(
              'Chưa đọc được trạng thái xung đột ghi chú.',
              style: TextStyle(color: colors.error),
            ),
          ] else if (isConnected && conflictState.isLoading) ...[
            const SizedBox(height: 8),
            const Text('Đang kiểm tra xung đột ghi chú…'),
          ],
          if (conflicts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                'Có ${conflicts.length} xung đột ghi chú trong Sổ học',
                style: type.titleMedium?.copyWith(
                  color: colors.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (conflicts.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final conflict in conflicts)
              Padding(
                key: ValueKey(conflict.noteId),
                padding: const EdgeInsets.only(bottom: 10),
                child: _ConflictResolutionCard(
                  conflict: conflict,
                  point: pointById[conflict.grammarId],
                  status: _resolutions[conflict.noteId],
                  onResolve: (keepLocal) =>
                      _resolve(conflict, keepLocal, session),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text('Mẫu đã lưu (${data.saved.length})'),
                labelStyle: type.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: !showNotes ? tones.onPrimaryFixed : colors.onSurface,
                ),
                selectedColor: tones.primaryFixed,
                selected: !showNotes,
                onSelected: (_) => setState(() => showNotes = false),
              ),
              ChoiceChip(
                label: Text(
                  loadedNotes != null
                      ? 'Ghi chú (${loadedNotes.length})'
                      : 'Ghi chú',
                ),
                labelStyle: type.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: showNotes ? tones.onPrimaryFixed : colors.onSurface,
                ),
                selectedColor: tones.primaryFixed,
                selected: showNotes,
                onSelected: (_) => setState(() {
                  showNotes = true;
                  if (subFilter == 'Có ghi chú') subFilter = 'Tất cả';
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text(
            'Lọc theo',
            style: type.labelMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final filter in [
                'Tất cả',
                'N5',
                'N4',
                if (!showNotes) 'Có ghi chú',
              ])
                FilterChip(
                  label: Text(filter),
                  selected: subFilter == filter,
                  onSelected: (_) => setState(() => subFilter = filter),
                ),
            ],
          ),
          if (!showNotes && needsReview > 0) ...[
            const SizedBox(height: 8),
            Text(
              '$needsReview mẫu đã đánh dấu cần ôn',
              style: type.labelMedium,
            ),
          ],
          const SizedBox(height: 16),
        ];

        if (!showNotes && data.saved.isNotEmpty) {
          final saved = data.saved.where((point) {
            if (subFilter == 'N5') return point.level == 'N5';
            if (subFilter == 'N4') return point.level == 'N4';
            if (subFilter == 'Có ghi chú') {
              return (notesByGrammar[point.id] ?? const []).isNotEmpty;
            }
            return true;
          }).toList();

          if (saved.isNotEmpty) {
            return LearningListPage(
              storageKey: 'notebook-saved',
              controller: widget.scrollController,
              header: header,
              itemCount: saved.length,
              footer: _OfflineFooter(colors: colors),
              itemBuilder: (context, index) {
                final point = saved[index];
                final pointNotes = notesByGrammar[point.id] ?? const [];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: tones.subtleBorder.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GrammarEntry(
                          point: point,
                          status: data.summary.statusOf(point.id),
                          saved: true,
                        ),
                        if (point.examples.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          GrammarExamplePanel(example: point.examples.first),
                        ],
                        for (final note in pointNotes.take(1))
                          Container(
                            margin: const EdgeInsets.only(top: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHigh.withValues(
                                alpha: 0.65,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.lightbulb_outline,
                                  size: 16,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text('Ghi nhớ: ${note.content}'),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final compact =
                                constraints.maxWidth < 380 ||
                                MediaQuery.textScalerOf(context).scale(1) >
                                    1.35;
                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        openGrammar(context, point),
                                    icon: const Icon(Icons.edit_note),
                                    label: const Text('Chi tiết và ghi chú'),
                                  ),
                                  const SizedBox(height: 8),
                                  FilledButton.tonalIcon(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PracticeSetupScreen(
                                          initialGrammarId: point.id,
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(Icons.play_arrow_outlined),
                                    label: const Text('Luyện thử'),
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        openGrammar(context, point),
                                    icon: const Icon(Icons.edit_note, size: 18),
                                    label: const Text(
                                      'Chi tiết và ghi chú',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonalIcon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => PracticeSetupScreen(
                                        initialGrammarId: point.id,
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.play_arrow_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Luyện thử'),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          }

          return LearningPage(
            storageKey: 'notebook-saved-filtered-empty',
            controller: widget.scrollController,
            children: [
              ...header,
              LearningSection(
                children: [
                  if (subFilter == 'Có ghi chú' && loadedNotes == null)
                    Text(
                      notes.hasError
                          ? 'Chưa đọc được ghi chú. Mở mục Ghi chú để thử lại.'
                          : 'Đang đọc ghi chú…',
                    )
                  else
                    const Text('Chưa có mẫu đã lưu phù hợp bộ lọc này.'),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => setState(() => subFilter = 'Tất cả'),
                    child: const Text('Xem tất cả mẫu đã lưu'),
                  ),
                ],
              ),
            ],
          );
        }

        if (showNotes && loadedNotes != null && loadedNotes.isNotEmpty) {
          final items = loadedNotes.where((note) {
            final point = pointById[note.grammarId];
            if (subFilter == 'N5') return point?.level == 'N5';
            if (subFilter == 'N4') return point?.level == 'N4';
            return true;
          }).toList();

          if (items.isNotEmpty) {
            return LearningListPage(
              storageKey: 'notebook-notes',
              controller: widget.scrollController,
              header: header,
              itemCount: items.length,
              footer: _OfflineFooter(colors: colors),
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: NotebookNote(note: items[index], points: data.points),
              ),
            );
          }

          return LearningPage(
            storageKey: 'notebook-notes-filtered-empty',
            controller: widget.scrollController,
            children: [
              ...header,
              LearningSection(
                children: [
                  const Text('Chưa có ghi chú phù hợp bộ lọc này.'),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => setState(() => subFilter = 'Tất cả'),
                    child: const Text('Xem tất cả ghi chú'),
                  ),
                ],
              ),
            ],
          );
        }

        return LearningPage(
          storageKey: showNotes
              ? 'notebook-notes-empty'
              : 'notebook-saved-empty',
          controller: widget.scrollController,
          children: [
            ...header,
            if (!showNotes || loadedNotes != null)
              LearningSection(
                children: [
                  Icon(
                    showNotes
                        ? Icons.edit_note_outlined
                        : Icons.bookmark_add_outlined,
                    size: 36,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    showNotes ? 'Chưa có ghi chú.' : 'Chưa có mẫu đã lưu.',
                    textAlign: TextAlign.center,
                    style: type.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    showNotes
                        ? 'Mở một mẫu ngữ pháp để viết ghi chú đầu tiên.'
                        : 'Chọn “Lưu mẫu” trong trang chi tiết để xem lại ở đây.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: widget.onBrowse,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(
                      showNotes ? 'Chọn mẫu để ghi chú' : 'Đến kho ngữ pháp',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            else
              notes.when(
                skipLoadingOnRefresh: false,
                loading: () => const LinearProgressIndicator(
                  semanticsLabel: 'Đang đọc ghi chú',
                ),
                error: (_, _) => LearningSection(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.error_outline, color: colors.error),
                        const SizedBox(width: 8),
                        const Expanded(child: Text('Chưa đọc được ghi chú.')),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => ref.invalidate(notebookNotesProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại ghi chú'),
                    ),
                  ],
                ),
                data: (_) => const SizedBox.shrink(),
              ),
          ],
        );
      },
    );
  }
}

class NotebookNote extends ConsumerWidget {
  const NotebookNote({super.key, required this.note, required this.points});
  final Note note;
  final List<GrammarPoint> points;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final repo = ref.watch(learningRepositoryProvider);
    final conflictState = ref.watch(noteConflictsProvider);
    final conflicts = conflictState.valueOrNull ?? const <NoteConflict>[];
    final isConflicted = conflicts.any((c) => c.noteId == note.id);
    GrammarPoint? point;
    for (final item in points) {
      if (item.id == note.grammarId) {
        point = item;
        break;
      }
    }
    final grammar = point;
    return LearningSection(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (grammar != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  grammar.level,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            Text(
              grammar?.pattern ?? 'Mẫu chưa có trong kho đã tải',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: grammar == null ? 18 : 24,
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (isConflicted)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Đang xung đột',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(note.content),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (grammar != null)
              TextButton.icon(
                onPressed: () => openGrammar(context, grammar),
                icon: const Icon(Icons.edit_note_outlined),
                label: const Text('Mở mẫu và chỉnh ghi chú'),
              )
            else
              Text(
                'Ghi chú vẫn được giữ trên máy. Tải lại kho để mở mẫu liên quan.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            if (kDebugMode &&
                !ref.watch(configProvider).connected &&
                repo is LocalLearningRepository &&
                conflictState.asData != null &&
                !conflictState.isLoading &&
                !isConflicted)
              TextButton.icon(
                key: ValueKey('simulate-conflict-${note.id}'),
                onPressed: () async {
                  await repo.simulateNoteConflict(note);
                },
                icon: const Icon(Icons.merge_type_rounded, size: 18),
                label: const Text('Mô phỏng xung đột đồng bộ'),
              ),
          ],
        ),
      ],
    );
  }
}

class _ConflictResolutionCard extends StatelessWidget {
  const _ConflictResolutionCard({
    required this.conflict,
    required this.point,
    required this.status,
    required this.onResolve,
  });

  final NoteConflict conflict;
  final GrammarPoint? point;
  final _Resolution? status;
  final ValueChanged<bool> onResolve;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final locked = status?.locked ?? false;
    final copy = conflict.remoteDeleted && !conflict.localDeleted;
    final bothDeleted = conflict.remoteDeleted && conflict.localDeleted;
    final message = switch (status) {
      _Resolution.saving || _Resolution.saved => 'Đang lưu lựa chọn…',
      _Resolution.failed => 'Chưa lưu được lựa chọn. Hãy thử lại.',
      _Resolution.review =>
        'Ghi chú đã thay đổi. Hãy xem lại hai bản trước khi chọn.',
      null => null,
    };

    return Container(
      key: ValueKey('conflict-card-${conflict.noteId}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.tertiary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.merge_type_rounded, size: 20, color: colors.tertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chọn bản ghi chú · ${point?.pattern ?? conflict.grammarId}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            conflict.remoteDeleted
                ? 'Ghi chú đã bị xóa trên máy chủ.'
                : conflict.localDeleted
                ? 'Bạn đã xóa ghi chú trên máy, nhưng bản trên máy chủ đã thay đổi.'
                : 'Hai bản có nội dung khác nhau. Hãy đọc cả hai trước khi chọn bản muốn giữ.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conflict.localDeleted
                      ? 'Đã xóa trên máy này'
                      : 'Bản trên máy này',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(conflict.localContent),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bản trên máy chủ',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.secondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  conflict.remoteDeleted ? 'Đã xóa' : conflict.remoteContent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (message != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: status == _Resolution.failed
                      ? colors.error
                      : colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            conflict.remoteDeleted
                ? 'Chấp nhận xóa sẽ bỏ bản trên thiết bị.'
                : 'Dùng bản trên máy chủ sẽ thay nội dung trên thiết bị.',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: ValueKey('conflict-use-remote-${conflict.noteId}'),
            onPressed: locked ? null : () => onResolve(false),
            icon: const Icon(Icons.cloud_download_outlined, size: 18),
            label: Text(
              conflict.remoteDeleted
                  ? 'Chấp nhận xóa'
                  : 'Dùng bản trên máy chủ',
            ),
          ),
          if (!bothDeleted) ...[
            const SizedBox(height: 16),
            Text(
              copy
                  ? 'Nội dung trên máy sẽ được lưu thành ghi chú mới. Bản cũ vẫn được xóa.'
                  : conflict.localDeleted
                  ? 'Xác nhận để xóa cả bản đã sửa trên máy chủ.'
                  : 'Giữ bản trên máy sẽ dùng nội dung này để thay bản trên máy chủ khi đồng bộ.',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: ValueKey('conflict-keep-local-${conflict.noteId}'),
              onPressed: locked ? null : () => onResolve(true),
              icon: const Icon(Icons.smartphone_outlined, size: 18),
              label: Text(
                copy
                    ? 'Lưu thành ghi chú mới'
                    : conflict.localDeleted
                    ? 'Xác nhận xóa trên máy chủ'
                    : 'Giữ bản trên máy',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerStatPill extends StatelessWidget {
  const _BannerStatPill({
    required this.icon,
    required this.label,
    required this.colors,
  });

  final IconData icon;
  final String label;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: colors.surfaceContainerLowest.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.primary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

class _OfflineFooter extends StatelessWidget {
  const _OfflineFooter({required this.colors});
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.offline_pin_outlined, size: 18, color: colors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Bạn có thể xem lại nội dung đã lưu trên thiết bị khi ngoại tuyến.',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    ),
  );
}

class _NotebookSkeleton extends StatelessWidget {
  const _NotebookSkeleton({
    this.controller,
    required this.colors,
    required this.tones,
  });

  final ScrollController? controller;
  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) => LearningPage(
    storageKey: 'notebook-loading',
    controller: controller,
    children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sổ học cá nhân',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const SkeletonBox(width: 150, height: 14, borderRadius: 12),
              ],
            ),
          ),
          const SkeletonBox(width: 40, height: 40, borderRadius: 12),
        ],
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < 3; i++) ...[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: tones.subtleBorder.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  SkeletonBox(width: 38, height: 22, borderRadius: 8),
                  SizedBox(width: 10),
                  SkeletonBox(width: 150, height: 22, highlighted: true),
                ],
              ),
              const SizedBox(height: 10),
              const FractionallySizedBox(
                widthFactor: 0.72,
                child: SkeletonBox(height: 15),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.85,
                      child: SkeletonBox(height: 15, highlighted: true),
                    ),
                    SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      child: SkeletonBox(height: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
    ],
  );
}
