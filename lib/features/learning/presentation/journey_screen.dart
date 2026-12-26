import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/journey.dart';
import '../../practice/domain/tutor_units.dart';
import 'journey_chapter_screen.dart';
import '../../settings/domain/companion.dart';
import '../../settings/presentation/companion_screen.dart';
import 'journey_map.dart';

class JourneyButton extends ConsumerWidget {
  const JourneyButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(tutorLessonProvider) == null) return const SizedBox.shrink();
    final points = ref.watch(catalogProvider).asData?.value.points;
    if (points == null ||
        !points.any((p) => findTutor(p.id, p.pattern) != null)) {
      return const SizedBox.shrink();
    }
    return FilledButton.tonalIcon(
      onPressed: () => _expandJourney(context),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      icon: const Icon(Icons.route_rounded, size: 19),
      label: const Text('Hành trình'),
    );
  }
}

void _expandJourney(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => const _JourneyScreen()),
);

class _JourneyScreen extends ConsumerWidget {
  const _JourneyScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(companionProvider).asData?.value ?? const Companion();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hành trình Phú Sĩ'),
        actions: [
          if (ref.watch(customizeCompanionProvider) != null)
            IconButton(
              tooltip: 'Tùy chỉnh ${pet.name}',
              onPressed: () => editCompanion(context),
              icon: const Icon(Icons.checkroom_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: JourneySection(availableHeight: box.maxHeight - 56),
          ),
        ),
      ),
    );
  }
}

// Only the map selection is shared between the two views. Progress comes from the lesson store.
final _selectionProvider =
    StateProvider.autoDispose<({String level, String? id})>((ref) {
      final level = ref.watch(
        profileProvider.select((p) => p.valueOrNull?.level),
      );
      return (level: level ?? 'N5', id: null);
    });

class JourneySection extends ConsumerWidget {
  const JourneySection({super.key, this.availableHeight, this.active = true});
  final double? availableHeight;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (level: level, id: selectedId) = ref.watch(_selectionProvider);
    void select(String level, String? id) {
      ref.read(_selectionProvider.notifier).state = (level: level, id: id);
    }

    final state = ref.watch(journeyProvider(level));
    final pet = ref.watch(companionProvider).asData?.value ?? const Companion();
    final chapters = state.valueOrNull ?? const <JourneyChapter>[];
    final done = chapters.where((c) => c.done).length;
    final selected = chapters.indexWhere((c) => c.id == selectedId);
    final index = selected < 0 ? journeyPosition(chapters) : selected;

    Future<void> open({required bool start}) async {
      final chapter = chapters[index];
      final lesson = chapter.next;
      if (start) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => journeyLessonPage(lesson)),
        );
        if (!context.mounted) return;
      }
      JourneyChapter? latest() => ref
          .read(journeyProvider(level))
          .valueOrNull
          ?.where((c) => c.id == chapter.id)
          .firstOrNull;
      final updated = latest();
      if (!start ||
          (!lesson.done &&
              updated != null &&
              !updated.done &&
              updated.lessons.any(
                (l) => l.point.id == lesson.point.id && l.done,
              ))) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                JourneyChapterScreen(level: level, chapterId: chapter.id),
          ),
        );
        if (!context.mounted) return;
      }
      select(level, latest()?.done == true ? null : chapter.id);
    }

    final colors = Theme.of(context).colorScheme;

    final inline = availableHeight == null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inline)
              Padding(
                padding: const EdgeInsets.only(left: 18, right: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Hành trình của ${pet.name}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Mở hành trình toàn màn hình',
                      onPressed: () => _expandJourney(context),
                      icon: Icon(
                        Icons.open_in_full_rounded,
                        color: colors.primary,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final l in ['N5', 'N4'])
                    ChoiceChip(
                      label: Text(l),
                      selected: level == l,
                      onSelected: (_) => select(l, null),
                    ),
                  if (chapters.isNotEmpty)
                    Text(
                      done == chapters.length
                          ? 'Đã hoàn thành hành trình $level'
                          : 'Hoàn thành $done/${chapters.length}',
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(color: colors.primary),
                    ),
                ],
              ),
            ),
            if (state.hasError)
              TextButton(
                onPressed: () {
                  ref.invalidate(catalogProvider);
                  ref.invalidate(tutorProgressProvider);
                  ref.invalidate(practiceAttemptsProvider);
                  ref.invalidate(cachedQuestionsProvider);
                  ref.invalidate(learningSummaryProvider);
                },
                child: const Text('Chưa tải được hành trình. Thử lại'),
              )
            else if (state.isLoading)
              const LinearProgressIndicator()
            else if (chapters.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    'Chưa có bài học $level trong kho hiện tại.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              JourneyMap(
                availableHeight: availableHeight ?? 668,
                key: ValueKey(chapters.map((c) => c.id).join('/')),
                pet: pet,
                chapters: chapters,
                selected: index,
                visible: active && (ModalRoute.isCurrentOf(context) ?? true),
                onSelect: (i) => select(level, chapters[i].id),
                onStart: () => open(start: true),
                onDetails: () => open(start: false),
              ),
          ],
        ),
      ),
    );
  }
}
