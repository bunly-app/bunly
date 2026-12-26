import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../grammar/presentation/grammar_detail_screen.dart';
import '../../practice/domain/practice_engine.dart';
import '../../practice/domain/tutor.dart';
import '../../practice/presentation/frog_coach.dart';
import '../../practice/presentation/practice_screen.dart';
import '../../practice/presentation/tutor_screen.dart';
import '../domain/journey.dart';

Widget journeyLessonPage(JourneyLesson lesson) => lesson.hasTutor
    ? TutorScreen(
        id: lesson.point.id,
        replay: lesson.tutorStage == TutorStage.complete,
      )
    : GrammarDetailScreen(point: lesson.point);

class JourneyChapterScreen extends ConsumerWidget {
  const JourneyChapterScreen({
    super.key,
    required this.level,
    required this.chapterId,
  });
  final String level, chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(journeyProvider(level));
    final chapters = state.valueOrNull;
    final index = chapters?.indexWhere((c) => c.id == chapterId) ?? -1;
    final chapter = index < 0 ? null : chapters![index];
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    void practice(List<JourneyLesson> lessons) {
      final questions = lessons.expand((l) => l.questions).toList();
      final pool = ref.read(cachedQuestionsProvider).valueOrNull;
      final catalog = ref.read(catalogProvider).valueOrNull;
      if (questions.isEmpty || pool == null || catalog == null) return;
      open(
        CuratedPracticeSessionScreen(
          questions: questions,
          pool: pool,
          catalogById: {for (final p in catalog.points) p.id: p},
          source: lessons.length == 1
              ? PracticeSessionSource.byGrammar
              : PracticeSessionSource.custom,
        ),
      );
    }

    final count = chapter?.lessons.expand((l) => l.questions).length ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(index < 0 ? level : '$level · Chặng ${index + 1}'),
      ),
      body: SafeArea(
        child: chapter == null
            ? Center(
                child: state.isLoading
                    ? const CircularProgressIndicator()
                    : const Text('Chưa tải được bài học.'),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          chapter.title,
                          style: text.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Đã xong ${chapter.completed}/${chapter.lessons.length} bài',
                          style: text.labelLarge?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: chapter.completed / chapter.lessons.length,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 6),
                        FrogCoach(
                          chapter.done
                              ? 'Xong cả chặng rồi! Đập tay nào!'
                              : 'Chọn “Đặt câu” để học cùng mình, hoặc “Luyện” để làm bài tập nhé!',
                          tone: chapter.done
                              ? CoachTone.finish
                              : CoachTone.prompt,
                        ),
                        const SizedBox(height: 6),
                        if (!chapter.done) ...[
                          FilledButton(
                            key: const ValueKey('chapter-continue'),
                            onPressed: () =>
                                open(journeyLessonPage(chapter.next)),
                            child: Text(
                              '${chapter.status == JourneyStatus.fresh ? "Bắt đầu" : "Học tiếp"} · ${chapter.next.point.pattern}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (count > 0)
                          OutlinedButton.icon(
                            key: const ValueKey('chapter-practice'),
                            icon: const Icon(Icons.quiz_outlined, size: 19),
                            onPressed: () => practice(chapter.lessons),
                            label: Text(
                              'Luyện cả chặng · $count câu',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        const SizedBox(height: 12),
                        for (final (i, lesson) in chapter.lessons.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: lesson == chapter.next && !chapter.done
                                  ? colors.secondaryContainer
                                  : colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(18),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: ValueKey(
                                  'chapter-lesson-${lesson.point.id}',
                                ),
                                onTap: () => open(
                                  GrammarDetailScreen(
                                    point: lesson.point,
                                    returnToJourney: true,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    12,
                                    8,
                                    12,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: lesson.done
                                            ? colors.primary
                                            : colors.surface,
                                        child: lesson.done
                                            ? Icon(
                                                Icons.check_rounded,
                                                color: colors.onPrimary,
                                                size: 20,
                                                semanticLabel: 'Đã xong',
                                              )
                                            : Text(
                                                '${i + 1}',
                                                style: text.labelLarge
                                                    ?.copyWith(
                                                      color: colors.primary,
                                                    ),
                                              ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              lesson.point.pattern,
                                              locale: const Locale('ja'),
                                              style: text.titleMedium?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            Text(
                                              lesson.point.meaning,
                                              style: text.bodyMedium,
                                            ),
                                            if (lesson.status ==
                                                JourneyStatus.active)
                                              Text(
                                                'Đang học',
                                                style: text.labelMedium
                                                    ?.copyWith(
                                                      color: colors.primary,
                                                    ),
                                              ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                if (lesson.hasTutor)
                                                  FilledButton.tonalIcon(
                                                    key: ValueKey(
                                                      'chapter-tutor-${lesson.point.id}',
                                                    ),
                                                    onPressed: () => open(
                                                      journeyLessonPage(lesson),
                                                    ),
                                                    icon: const Icon(
                                                      Icons
                                                          .chat_bubble_outline_rounded,
                                                      size: 17,
                                                    ),
                                                    label: const Text(
                                                      'Đặt câu',
                                                    ),
                                                    style: FilledButton.styleFrom(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 8,
                                                          ),
                                                      backgroundColor:
                                                          colors.primary,
                                                      foregroundColor:
                                                          colors.onPrimary,
                                                      textStyle:
                                                          const TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                  ),
                                                if (lesson.questions.isNotEmpty)
                                                  TextButton(
                                                    key: ValueKey(
                                                      'chapter-practice-${lesson.point.id}',
                                                    ),
                                                    onPressed: () =>
                                                        practice([lesson]),
                                                    child: const Text('Luyện'),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Text(
                          'Mỗi bài được tính một lần khi bạn hoàn thành phần gia sư, tự trả lời đúng từng câu luyện hoặc chọn “Đã nắm”.',
                          style: text.bodySmall,
                        ),
                        if (chapter.done) ...[
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Về bản đồ'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
