import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/journey.dart';
import '../../practice/domain/tutor_units.dart';
import '../../practice/presentation/tutor_screen.dart';
import '../../practice/presentation/dialogue_screen.dart';
import '../../practice/domain/daily_lesson.dart';
import '../../practice/domain/practice_engine.dart';
import '../../practice/presentation/scene_screen.dart';
import '../../practice/presentation/ink_trip_screen.dart';

import '../../practice/presentation/practice_screen.dart';
import '../domain/personal_repository.dart';
import 'learning_widgets.dart';
import '../../settings/presentation/companion_screen.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key, required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(learningOverviewProvider);
    final profile = ref.watch(profileProvider);

    final dueAsync = ref.watch(dueReviewStatesProvider);
    final questionsAsync = ref.watch(cachedQuestionsProvider);
    final attemptsAsync = ref.watch(practiceAttemptsProvider);

    final tutorReady = ref.watch(tutorLessonProvider) != null;
    final checkpoint = ref.watch(checkpointProvider);
    final states = [
      profile,
      dueAsync,
      questionsAsync,
      attemptsAsync,
      checkpoint,
    ];
    if (states.any((s) => s.hasError)) {
      return _DailyError(
        message: 'Chưa đọc được bài học.',
        onRetry: () {
          ref.invalidate(profileProvider);
          ref.invalidate(dueReviewStatesProvider);
          ref.invalidate(cachedQuestionsProvider);
          ref.invalidate(practiceAttemptsProvider);
          ref.invalidate(checkpointProvider);
        },
      );
    }
    if (states.any((s) => s.isLoading)) {
      return const _TodaySkeleton();
    }
    final bank = questionsAsync.requireValue;
    final level = profile.requireValue.level;
    final resume = checkpoint.requireValue;
    final colors = Theme.of(context).colorScheme;
    return overview.when(
      loading: () => const _TodaySkeleton(),
      error: (_, _) => _DailyError(
        message: 'Chưa đọc được nội dung học hôm nay.',
        onRetry: () {
          ref.invalidate(catalogProvider);
          ref.invalidate(learningSummaryProvider);
        },
      ),
      data: (data) {
        final catalog = {for (final p in data.points) p.id: p};
        final lesson = chooseLesson(
          level: level,
          resume: resume != null,
          bank: bank,
          catalog: catalog,
          due: dueAsync.requireValue,
          attempts: attemptsAsync.requireValue,
          marked: data.withStatus(LearningStatus.review).map((p) => p.id),
        );
        final count = lesson.questions.length;
        final first = catalog[lesson.questions.firstOrNull?.grammarId];
        final (title, detail, cta) = switch (lesson.action) {
          DailyAction.resume => (
            'Xin phép bật flash',
            resume!.contextLine,
            'Học tiếp · 1 câu',
          ),
          DailyAction.scene => (
            'Xin phép chụp ảnh',
            'Bạn đang ở bảo tàng. Hỏi nhân viên xem bạn có được chụp tranh không.',
            'Bắt đầu · 2 phút',
          ),
          DailyAction.due => (
            '${dueAsync.requireValue.length} mẫu đến hạn ôn',
            '${first?.pattern} · ${first?.meaning}',
            'Ôn ngay ($count câu)',
          ),
          DailyAction.mistakes => (
            'Thử lại câu bạn từng nhầm',
            '${first?.pattern} · ${first?.meaning}',
            'Thử lại · $count câu',
          ),
          DailyAction.marked => (
            'Bạn đã chọn ôn',
            '${first?.pattern} · ${first?.meaning}',
            'Ôn ngay ($count câu)',
          ),
          DailyAction.practice => (
            'Luyện ngữ pháp $level',
            '${first?.pattern} · ${first?.meaning}',
            'Luyện $count câu',
          ),
          DailyAction.browse => (
            'Tìm một mẫu ngữ pháp',
            'Chưa có bài luyện phù hợp trên máy.',
            'Mở kho ngữ pháp',
          ),
        };
        void open(Widget page) => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => page),
        );
        final review = selectCuratedPracticeQuestions(
          bank: bank,
          source: PracticeSessionSource.byGrammar,
          catalogById: catalog,
          dueReviewStates: const [],
          attempts: const [],
          grammarId: data.points
              .where((p) => p.pattern == '〜てもいい' && p.level == 'N5')
              .firstOrNull
              ?.id,
          maxQuestions: 2,
        );
        final now = DateTime.now();
        final finished =
            lesson.action == DailyAction.scene &&
            practicedPairToday(review, attemptsAsync.requireValue, now);
        final nextReview = finished
            ? ref
                  .watch(reviewStatesProvider)
                  .asData
                  ?.value
                  .where((state) => state.grammarId == review.first.grammarId)
                  .firstOrNull
                  ?.dueAt
                  ?.toLocal()
            : null;
        void openScene() => open(
          SceneScreen(
            resume: resume,
            review: review.isEmpty
                ? null
                : CuratedPracticeSessionScreen(
                    questions: review,
                    pool: bank,
                    catalogById: catalog,
                    source: PracticeSessionSource.byGrammar,
                  ),
          ),
        );
        void start() {
          if (lesson.action == DailyAction.browse) {
            onBrowse();
            return;
          }
          if (count == 0) {
            openScene();
            return;
          }
          open(
            CuratedPracticeSessionScreen(
              questions: lesson.questions,
              pool: bank,
              catalogById: catalog,
              source: lesson.source,
            ),
          );
        }

        final chapters = tutorReady
            ? ref.watch(journeyProvider(level)).valueOrNull
            : null;
        final chapter = chapters == null || chapters.isEmpty
            ? null
            : chapters[journeyPosition(chapters)];
        final next = chapter == null || chapter.done ? null : chapter.next;
        final pick = next?.point;
        final stage = next?.tutorStage;
        final suggest =
            tutorReady &&
            pick != null &&
            resume == null &&
            (stage != null ||
                (!finished &&
                    (lesson.action == DailyAction.scene ||
                        lesson.action == DailyAction.practice)));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            Material(
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(24),
              color: colors.secondaryContainer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FujiBanner(height: suggest ? 152 : 100),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (suggest) ...[
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    '${pick.level} · ${stage == null ? "Bài hôm nay" : "Đang học"}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: colors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ),
                              Text(
                                pick.pattern,
                                locale: const Locale('ja'),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      color: colors.onSecondaryContainer,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            stage == null
                                ? pick.meaning
                                : tutorById[pick.id]!.prompt(stage).question,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: colors.onSecondaryContainer),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const ValueKey('daily-start'),
                            onPressed: () => stage == null
                                ? openGrammar(context, pick)
                                : open(TutorScreen(id: pick.id)),
                            icon: const Icon(Icons.arrow_forward),
                            iconAlignment: IconAlignment.end,
                            label: Text(
                              stage == null
                                  ? 'Học ${pick.pattern}'
                                  : 'Học tiếp',
                            ),
                          ),
                        ] else ...[
                          Text(
                            'Hôm nay · ${first?.level ?? (resume != null ? 'N5' : level)}',
                            key: const ValueKey('daily-lesson'),
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: colors.primary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            finished ? 'Đã ôn 2 câu xin phép' : title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          if (finished) ...[
                            Text(
                              '写真を撮ってもいいですか。',
                              locale: const Locale('ja'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            const Text('Tôi chụp ảnh được không?'),
                            if (nextReview != null &&
                                nextReview.isAfter(now)) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Ôn lại 〜てもいい vào ${nextReview.day}/${nextReview.month}/${nextReview.year}.',
                              ),
                            ],
                          ] else
                            Text(
                              detail,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          const SizedBox(height: 12),
                          if (finished)
                            OutlinedButton.icon(
                              key: const ValueKey('daily-start'),
                              onPressed: openScene,
                              icon: const Icon(Icons.replay_rounded),
                              label: const Text('Luyện lại hội thoại'),
                            )
                          else
                            FilledButton.icon(
                              key: const ValueKey('daily-start'),
                              onPressed: start,
                              icon: Icon(
                                lesson.action == DailyAction.browse
                                    ? Icons.search_rounded
                                    : Icons.arrow_forward_rounded,
                              ),
                              iconAlignment: IconAlignment.end,
                              label: Text(cta),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Bài luyện khác'),
                onPressed: () async {
                  final selected = await showModalBottomSheet<int>(
                    context: context,
                    showDragHandle: true,
                    builder: (sheet) => SafeArea(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, name) in [
                              'Bảo tàng · Hội thoại N5',
                              'Đối đáp Nhật · Việt',
                              'Vẽ trợ từ · Chuyến đi Phú Sĩ',
                              'Tùy chỉnh bài luyện',
                            ].indexed)
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: colors.secondaryContainer,
                                  child: Icon(
                                    const [
                                      Icons.museum_outlined,
                                      Icons.forum_outlined,
                                      Icons.draw_outlined,
                                      Icons.tune_rounded,
                                    ][i],
                                    color: colors.primary,
                                  ),
                                ),
                                title: Text(name),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => Navigator.pop(sheet, i),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                  if (!context.mounted) return;
                  switch (selected) {
                    case 0:
                      openScene();
                    case 1:
                      open(const DialogueScreen());
                    case 2:
                      open(const InkTripScreen());
                    case 3:
                      open(const PracticeSetupScreen());
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DailyError extends StatelessWidget {
  const _DailyError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(message),
      TextButton(onPressed: onRetry, child: const Text('Thử lại')),
    ],
  );
}

class _TodaySkeleton extends StatelessWidget {
  const _TodaySkeleton();
  @override
  Widget build(BuildContext context) => const SkeletonBox(height: 110);
}

class GalleryPainter extends CustomPainter {
  const GalleryPainter();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = (size.width / 360).clamp(0.0, size.height / 176);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffefe2c9),
    );
    canvas.translate(
      (size.width - 360 * scale) / 2,
      (size.height - 176 * scale) / 2,
    );
    canvas.scale(scale);
    void rect(double x, double y, double w, double h, int c) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = Color(c));
    void circle(double x, double y, double r, int c) =>
        canvas.drawCircle(Offset(x, y), r, Paint()..color = Color(c));
    const green = 0xff134c41, cream = 0xfffff3d8, ink = 0xff193733;
    rect(0, 0, 360, 176, 0xffefe2c9);
    rect(233, 0, size.width / scale, 176, 0xffdfcfb3);
    rect(20, 18, 196, 134, ink);
    rect(24, 22, 188, 126, cream);
    rect(33, 31, 170, 108, 0xff94c7be);
    circle(79, 67, 22, 0xffd85531);
    canvas.drawPath(
      Path()
        ..moveTo(36, 128)
        ..lineTo(129, 56)
        ..lineTo(143, 56)
        ..lineTo(203, 114)
        ..lineTo(203, 136)
        ..close(),
      Paint()..color = const Color(0xff325669),
    );
    canvas.drawPath(
      Path()
        ..moveTo(95, 83)
        ..lineTo(129, 56)
        ..lineTo(143, 56)
        ..lineTo(166, 79)
        ..lineTo(144, 69)
        ..lineTo(136, 84)
        ..lineTo(128, 69)
        ..close(),
      Paint()..color = const Color(cream),
    );
    rect(33, 117, 170, 22, green);
    for (double x = 39; x < 185; x += 29) {
      rect(x, 124, 17, 1, cream);
      rect(x + 7, 131, 12, 1, cream);
    }
    circle(292, 137, 42, green);
    circle(292, 72, 34, ink);
    rect(258, 72, 68, 31, ink);
    circle(292, 76, 25, 0xffeda674);
    circle(283, 75, 2, ink);
    circle(301, 75, 2, ink);
    canvas.drawArc(
      const Rect.fromLTWH(285, 78, 14, 10),
      0,
      3.14,
      false,
      Paint()
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..color = const Color(ink),
    );
    rect(302, 116, 17, 9, cream);
    rect(226, 135, size.width / scale, 41, 0xffb67550);
    rect(225, 135, size.width / scale, 6, ink);
    rect(111, 136, 70, 40, ink);
    rect(130, 130, 24, 10, ink);
    circle(146, 156, 18, cream);
    circle(146, 156, 14, ink);
    circle(144, 153, 6, 0xff80b6ad);
  }

  @override
  bool shouldRepaint(GalleryPainter oldDelegate) => false;
}
