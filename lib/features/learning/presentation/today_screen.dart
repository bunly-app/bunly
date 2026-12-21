import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../analysis/presentation/sentence_review_screen.dart';
import '../../practice/domain/daily_lesson.dart';
import '../../practice/domain/practice_engine.dart';
import '../../practice/presentation/scene_screen.dart';

import '../../practice/presentation/practice_screen.dart';
import '../domain/personal_repository.dart';
import 'learning_widgets.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key, required this.onBrowse, this.scrollController});

  final VoidCallback onBrowse;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(learningOverviewProvider);
    final profile = ref.watch(profileProvider);

    final dueAsync = ref.watch(dueReviewStatesProvider);
    final questionsAsync = ref.watch(cachedQuestionsProvider);
    final attemptsAsync = ref.watch(practiceAttemptsProvider);

    final checkpoint = ref.watch(checkpointProvider);
    final states = [
      profile,
      dueAsync,
      questionsAsync,
      attemptsAsync,
      checkpoint,
    ];
    if (states.any((s) => s.hasError)) {
      return LearningError(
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
      error: (_, _) => LearningError(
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

        return LearningPage(
          storageKey: 'today',
          controller: scrollController,
          children: [
            LearningHeading(
              'Hôm nay · ${first?.level ?? (resume != null ? 'N5' : level)}',
              key: const ValueKey('daily-lesson'),
              trailing: Text(
                switch (lesson.action) {
                  DailyAction.resume => 'Đang học',
                  DailyAction.scene => 'Hội thoại',
                  DailyAction.browse => 'Tra cứu mẫu',
                  DailyAction.practice => 'Luyện tập',
                  _ => 'Ôn tập',
                },
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: colors.primary),
              ),
            ),
            if (count == 0 && lesson.action != DailyAction.browse) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: (MediaQuery.sizeOf(context).shortestSide * 0.43)
                      .clamp(105.0, 220.0),
                  child: Semantics(
                    image: true,
                    label: 'Nhân viên bên tranh núi Phú Sĩ và máy ảnh',
                    child: CustomPaint(painter: const GalleryPainter()),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(detail, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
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
            const SizedBox(height: 22),
            LearningSection(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                for (final (icon, label, run)
                    in <(IconData, String, VoidCallback)>[
                      if (count != 0 || lesson.action == DailyAction.browse)
                        (
                          Icons.forum_outlined,
                          'Bảo tàng · Hội thoại N5',
                          openScene,
                        ),
                      (
                        Icons.document_scanner_outlined,
                        'Quét ảnh hoặc nhập câu',
                        () => open(const SentenceReviewScreen()),
                      ),
                      (
                        Icons.tune_rounded,
                        'Tùy chỉnh bài luyện',
                        () => open(const PracticeSetupScreen()),
                      ),
                    ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, size: 22),
                    title: Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                    onTap: run,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TodaySkeleton extends StatelessWidget {
  const _TodaySkeleton();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Đang tải bài hôm nay',
    child: const LearningPage(
      storageKey: 'today-loading',
      children: [
        SizedBox(
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 150, height: 24),
          ),
        ),
        SizedBox(height: 12),
        SkeletonBox(height: 154, borderRadius: 18),
        SizedBox(height: 20),
        SkeletonBox(height: 30, highlighted: true),
        SizedBox(height: 12),
        SkeletonBox(height: 16),
        SizedBox(height: 24),
        Stack(
          alignment: Alignment.center,
          children: [
            SkeletonBox(height: 48, borderRadius: 12),
            SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ],
    ),
  );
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
