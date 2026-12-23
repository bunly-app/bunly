import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/presentation/sentence_review_screen.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../ocr/domain/speech_draft.dart';
import '../domain/grammar_catalog.dart';
import 'recall_screen.dart';
import '../../learning/presentation/today_screen.dart';
import '../../learning/presentation/journey_screen.dart';
import '../../practice/domain/tutor_units.dart';

class GrammarScreen extends ConsumerStatefulWidget {
  const GrammarScreen({
    super.key,
    this.scrollController,
    this.searchFocus,
    this.active = true,
  });
  final bool active;
  final FocusNode? searchFocus;

  final ScrollController? scrollController;

  @override
  ConsumerState<GrammarScreen> createState() => _GrammarScreenState();
}

class _GrammarScreenState extends ConsumerState<GrammarScreen> {
  late final TextEditingController query;
  bool savedOnly = false;
  bool tutorOnly = false;
  bool manualRefreshing = false;

  void _openCatalog() {
    ref.read(grammarBrowseProvider.notifier).state = true;
  }

  void _returnToToday() {
    ref.read(grammarBrowseProvider.notifier).state = false;
    _clearFilters();
  }

  void _clearFilters() {
    FocusScope.of(context).unfocus();
    query.clear();
    ref.read(grammarFilterProvider.notifier).state = (
      query: '',
      level: null,
      category: null,
    );
    setState(() {
      savedOnly = false;
      tutorOnly = false;
    });
    final controller = widget.scrollController;
    if (controller != null && controller.hasClients) {
      controller.jumpTo(0);
    }
  }

  @override
  void initState() {
    super.initState();
    query = TextEditingController(text: ref.read(grammarFilterProvider).query);
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _refreshCatalog() async {
    if (manualRefreshing) return;
    setState(() => manualRefreshing = true);
    try {
      final _ = await ref.refresh(catalogProvider.future);
    } catch (_) {
      // Riverpod exposes AsyncError state cleanly via catalogProvider.
    } finally {
      if (mounted) setState(() => manualRefreshing = false);
    }
  }

  Future<void> _voiceSearch() async {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final draft = await ref.read(listenJapaneseSpeechProvider)(
        prompt: 'Hãy đọc mẫu ngữ pháp hoặc từ tiếng Nhật cần tìm...',
      );
      if (!mounted || draft == null) return;
      final spoken = draft.rawText.trim().replaceAll(RegExp(r'[。？！？!]+$'), '');
      if (spoken.isEmpty) return;
      final filter = ref.read(grammarFilterProvider);
      query.text = spoken;
      query.selection = TextSelection.collapsed(offset: spoken.length);
      ref.read(grammarFilterProvider.notifier).state = (
        query: spoken,
        level: filter.level,
        category: filter.category,
      );
      setState(() {});
    } on SpeechException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Chưa nhận diện được giọng nói.')),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(grammarFilterProvider);
    final tutorReady = ref.watch(tutorLessonProvider) != null;
    final results = ref
        .watch(filteredGrammarProvider)
        .whenData(
          (items) => tutorOnly
              ? items.where((p) => findTutor(p.id, p.pattern) != null).toList()
              : items,
        );
    final searching =
        savedOnly ||
        tutorOnly ||
        filter.query.trim().isNotEmpty ||
        filter.level != null ||
        filter.category != null;
    final summary = ref.watch(learningSummaryProvider);
    final catalog = ref.watch(catalogProvider);
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    const categoryNames = {
      'experience': 'Trải nghiệm',
      'desire': 'Mong muốn',
      'aspect': 'Trạng thái',
      'particles': 'Trợ từ',
      'existence': 'Tồn tại & Sở hữu',
      'tense_negation': 'Thì & Phủ định',
      'adjectives': 'Tính từ',
      'permission': 'Cho phép',
      'prohibition': 'Cấm đoán',
      'obligation': 'Bắt buộc',
      'request_suggestion': 'Đề nghị & Yêu cầu',
      'intention': 'Dự định & Mục đích',
      'simultaneous': 'Song song & Thời điểm',
      'sequence': 'Trình tự',
      'comparison': 'So sánh',
      'ability': 'Khả năng',
      'reason_contrast': 'Nguyên nhân & Tương phản',
      'condition': 'Điều kiện',
      'quoting_noun': 'Trích dẫn & Danh từ hóa',
      'giving_receiving': 'Cho & Nhận',
      'voice_politeness': 'Bị động, Sai khiến & Kính ngữ',
    };
    final categories = <String>{
      ...categoryNames.keys,
      if (filter.category != null) filter.category!,
      ...?catalog.valueOrNull?.points.map((point) => point.category),
    };
    final points = catalog.hasValue && !catalog.hasError
        ? catalog.requireValue.points
        : null;
    final hasJourney =
        tutorReady &&
        widget.searchFocus != null &&
        (points?.any((p) => findTutor(p.id, p.pattern) != null) ?? false);
    final browsing = ref.watch(grammarBrowseProvider);
    final inCatalog = searching || (hasJourney && browsing);
    final showJourney = hasJourney && !inCatalog;
    ref.listen(grammarBrowseProvider, (previous, open) {
      final controller = widget.scrollController;
      if (open && controller != null && controller.hasClients) {
        controller.jumpTo(0);
      }
    });
    final voiceAvailable = ref.watch(localSpeechAvailableProvider);
    final refreshing =
        manualRefreshing || (catalog.isLoading && catalog.hasValue);

    Widget levelFilter() => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final level in <String?>[null, 'N5', 'N4'])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  level == null
                      ? 'Tất cả'
                      : points == null
                      ? level
                      : '$level (${points.where((p) => p.level == level).length})',
                ),
                selected: filter.level == level,
                onSelected: (_) =>
                    ref.read(grammarFilterProvider.notifier).state = (
                      query: filter.query,
                      level: level,
                      category: filter.category,
                    ),
              ),
            ),
        ],
      ),
    );

    Widget categoryFilter() => PopupMenuButton<String>(
      tooltip: 'Lọc theo nhóm',
      initialValue: filter.category ?? '',
      onSelected: (value) => ref.read(grammarFilterProvider.notifier).state = (
        query: filter.query,
        level: filter.level,
        category: value.isEmpty ? null : value,
      ),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text('Mọi nhóm')),
        for (final id in categories)
          if (points == null || points.any((p) => p.category == id))
            PopupMenuItem(value: id, child: Text(categoryNames[id] ?? id)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.tune, size: 20, color: colors.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                categoryNames[filter.category] ?? filter.category ?? 'Mọi nhóm',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );

    final page = RefreshIndicator(
      onRefresh: _refreshCatalog,
      child: CustomScrollView(
        controller: widget.scrollController,
        key: const PageStorageKey('grammar-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!inCatalog)
                    _StudyGreeting(onBrowse: showJourney ? _openCatalog : null),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('grammar-search'),
                          focusNode: widget.searchFocus,
                          onTap: showJourney ? _openCatalog : null,
                          controller: query,
                          decoration: InputDecoration(
                            labelText: 'Tìm mẫu hoặc nghĩa',
                            labelStyle: Theme.of(context).textTheme.bodyMedium,
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: query.text.isEmpty && !voiceAvailable
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (query.text.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Xóa tìm kiếm',
                                          icon: const Icon(
                                            Icons.close,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            query.clear();
                                            ref
                                                .read(
                                                  grammarFilterProvider
                                                      .notifier,
                                                )
                                                .state = (
                                              query: '',
                                              level: filter.level,
                                              category: filter.category,
                                            );
                                            setState(() {});
                                          },
                                        ),
                                      if (voiceAvailable)
                                        IconButton(
                                          key: const ValueKey(
                                            'grammar-voice-search',
                                          ),
                                          tooltip:
                                              'Tìm bằng giọng nói tiếng Nhật',
                                          icon: const Icon(
                                            Icons.mic_none_outlined,
                                          ),
                                          color: colors.primary,
                                          onPressed: _voiceSearch,
                                        ),
                                    ],
                                  ),
                          ),
                          onChanged: (value) {
                            ref.read(grammarFilterProvider.notifier).state = (
                              query: value,
                              level: filter.level,
                              category: filter.category,
                            );
                            setState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: tones.subtleBorder.withValues(alpha: 0.45),
                          ),
                        ),
                        child: IconButton(
                          tooltip: 'Quét / nhập câu tiếng Nhật',
                          icon: const Icon(Icons.document_scanner_outlined),
                          color: colors.primary,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SentenceReviewScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!inCatalog &&
                      widget.searchFocus != null &&
                      points != null) ...[
                    TodayScreen(
                      onBrowse: () {
                        if (hasJourney) _openCatalog();
                        widget.searchFocus!.requestFocus();
                      },
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (!showJourney) ...[
                    LearningHeading(
                      'Kho ngữ pháp',
                      trailing: points == null
                          ? null
                          : Text(
                              '${points.length} mẫu',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: colors.primary),
                            ),
                    ),
                    if (inCatalog)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.only(right: 12),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Về bài hôm nay'),
                          onPressed: _returnToToday,
                        ),
                      ),
                    levelFilter(),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        categoryFilter(),
                        if (tutorReady &&
                            points != null &&
                            points.any(
                              (p) => findTutor(p.id, p.pattern) != null,
                            ) &&
                            points.any(
                              (p) => findTutor(p.id, p.pattern) == null,
                            ))
                          FilterChip(
                            label: const Text('Có gia sư'),
                            selected: tutorOnly,
                            onSelected: (value) =>
                                setState(() => tutorOnly = value),
                          ),
                        if (results.asData case final data?)
                          RecallButton(
                            data.value
                                .where(
                                  (point) =>
                                      !savedOnly ||
                                      (summary.asData?.value.saved.contains(
                                            point.id,
                                          ) ??
                                          false),
                                )
                                .toList(),
                          ),
                        FilterChip(
                          avatar: Icon(
                            savedOnly ? Icons.bookmark : Icons.bookmark_border,
                            size: 16,
                            color: savedOnly
                                ? colors.onPrimary
                                : colors.secondary,
                          ),
                          label: const Text('Chỉ mẫu đã lưu'),
                          selected: savedOnly,
                          onSelected: (value) =>
                              setState(() => savedOnly = value),
                        ),
                      ],
                    ),
                  ],
                  if (catalog.hasValue &&
                      !catalog.hasError &&
                      (refreshing ||
                          catalog.requireValue.origin ==
                              GrammarOrigin.cache)) ...[
                    const SizedBox(height: 12),
                    Material(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: refreshing ? null : _refreshCatalog,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              if (refreshing)
                                SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.primary,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.cloud_off_outlined,
                                  size: 16,
                                  color: colors.primary,
                                ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  refreshing
                                      ? 'Đang kiểm tra cập nhật…'
                                      : 'Đang đọc nội dung đã tải trên thiết bị; chưa cập nhật từ máy chủ.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                              ),
                              if (!refreshing)
                                Icon(
                                  Icons.refresh,
                                  size: 16,
                                  color: colors.primary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (!showJourney) const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (showJourney)
            SliverToBoxAdapter(child: JourneySection(active: widget.active))
          else if (results.hasError)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                child: LearningSection(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline, color: colors.error),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('Chưa tải được kho ngữ pháp.'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(catalogProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          else if (results.isLoading && !results.hasValue)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
              sliver: SliverToBoxAdapter(
                child: _GrammarListSkeleton(colors: colors, tones: tones),
              ),
            )
          else
            Builder(
              builder: (context) {
                final allPoints = results.requireValue;
                if (savedOnly && (!summary.hasValue || summary.hasError)) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                      child: LearningSection(
                        children: [
                          const Text('Chưa đọc được danh sách đã lưu.'),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(learningSummaryProvider),
                            child: const Text('Thử lại danh sách đã lưu'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final visiblePoints = savedOnly
                    ? allPoints
                          .where(
                            (point) =>
                                summary.requireValue.saved.contains(point.id),
                          )
                          .toList()
                    : allPoints;
                if (visiblePoints.isEmpty) {
                  final filtered =
                      tutorOnly ||
                      savedOnly ||
                      filter.level != null ||
                      filter.category != null ||
                      filter.query.isNotEmpty;
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                      child: LearningSection(
                        children: [
                          const Text('Không tìm thấy mẫu phù hợp.'),
                          if (filtered) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _clearFilters,
                              child: const Text('Xóa tìm kiếm và bộ lọc'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                  sliver: SliverList.builder(
                    itemCount: visiblePoints.length,
                    itemBuilder: (context, index) {
                      final point = visiblePoints[index];
                      final data = summary.valueOrNull;
                      final isFirst = index == 0;
                      final isLast = index == visiblePoints.length - 1;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(isFirst ? 16 : 0),
                            bottom: Radius.circular(isLast ? 16 : 0),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child:
                              data == null ||
                                  summary.hasError ||
                                  summary.isLoading
                              ? ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 6,
                                  ),
                                  title: Text(
                                    '${point.level} · ${point.pattern}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      point.meaning,
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => openGrammar(context, point),
                                )
                              : GrammarEntry(
                                  point: point,
                                  status: data.statusOf(point.id),
                                  saved: data.saved.contains(point.id),
                                ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
    final interceptBack = widget.active && hasJourney && inCatalog;
    return PopScope(
      canPop: !interceptBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && interceptBack) _returnToToday();
      },
      child: page,
    );
  }
}

class _StudyGreeting extends ConsumerWidget {
  const _StudyGreeting({this.onBrowse});
  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).asData?.value;
    final name = profile?.displayName.trim() ?? '';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Chào bạn!' : 'Chào $name!',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (profile != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${profile.level}  ·  ${profile.dailyMinutes} phút mỗi ngày',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onBrowse != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    MediaQuery.sizeOf(context).width.clamp(0.0, 600.0) * .48,
              ),
              child: FilledButton.tonalIcon(
                key: const ValueKey('open-grammar-catalog'),
                onPressed: onBrowse,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('Kho ngữ pháp', textAlign: TextAlign.center),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GrammarListSkeleton extends StatelessWidget {
  const _GrammarListSkeleton({required this.colors, required this.tones});

  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) {
    final widths = [0.55, 0.45, 0.62, 0.50, 0.58];
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: tones.subtleBorder.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < widths.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FractionallySizedBox(
                              widthFactor: widths[i],
                              child: const SkeletonBox(height: 18),
                            ),
                            const SizedBox(height: 8),
                            const FractionallySizedBox(
                              widthFactor: 0.78,
                              child: SkeletonBox(height: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      const SkeletonBox(
                        width: 44,
                        height: 24,
                        borderRadius: 12,
                      ),
                    ],
                  ),
                ),
                if (i < widths.length - 1)
                  Divider(height: 1, color: colors.surfaceContainer),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Icon(Icons.cloud_sync_outlined, size: 16, color: colors.secondary),
            Text(
              'Đang tải cấu trúc từ kho dữ liệu…',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.secondary),
            ),
          ],
        ),
      ],
    );
  }
}
