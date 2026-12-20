import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../practice/domain/practice_engine.dart';
import '../../practice/domain/practice_storage.dart';
import '../../practice/presentation/practice_history_screen.dart';
import '../domain/personal_repository.dart';
import 'learning_widgets.dart';
import 'profile_screen.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  LearningStatus? selected;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(learningOverviewProvider);
    final profile = ref.watch(profileProvider);
    final attemptsAsync = ref.watch(practiceAttemptsProvider);
    final reviewAsync = ref.watch(reviewStatesProvider);
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);

    final attempts =
        attemptsAsync.valueOrNull ?? const <PracticeAttemptEntry>[];
    final reviewStates = reviewAsync.valueOrNull ?? const <ReviewStateEntry>[];
    final analytics = computePracticeAnalytics(
      attempts: attempts,
      reviewStates: reviewStates,
      nowUtc: DateTime.now().toUtc(),
    );

    return overview.when(
      loading: () => _ProgressSkeleton(
        controller: widget.scrollController,
        colors: colors,
        tones: tones,
      ),
      error: (_, _) => LearningError(
        message: 'Chưa đọc được tiến độ.',
        onRetry: () {
          ref.invalidate(catalogProvider);
          ref.invalidate(learningSummaryProvider);
        },
      ),
      data: (data) {
        final masteredCount = data.withStatus(LearningStatus.mastered).length;
        final learningCount = data.withStatus(LearningStatus.learning).length;
        final reviewCount = data.withStatus(LearningStatus.review).length;
        final freshCount = data.withStatus(LearningStatus.fresh).length;
        final pointById = <String, GrammarPoint>{
          for (final p in data.points) p.id: p,
        };

        final hasAccuracyData = analytics.overall.independentAnswered > 0;
        final weekPercent = analytics.last7Days.accuracyPercent;
        final allPercent = analytics.overall.accuracyPercent;
        final type = Theme.of(context).textTheme;
        final heading = type.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        );
        final caption = type.labelMedium?.copyWith(
          color: colors.onSurfaceVariant,
        );
        final hasAttempts = attemptsAsync.hasValue && !attemptsAsync.hasError;
        final hasErrors = hasAttempts && analytics.unresolvedErrorCount > 0;
        return LearningPage(
          storageKey: 'progress',
          controller: widget.scrollController,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Tiến độ học tập',
                style: type.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 16),
            profile.when(
              data: (p) => Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                decoration: BoxDecoration(
                  color: tones.primaryFixed,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mục tiêu ${p.level}',
                          style: heading?.copyWith(color: tones.onPrimaryFixed),
                        ),
                        Text(
                          '${p.dailyMinutes} phút mỗi ngày',
                          style: type.labelMedium?.copyWith(
                            color: tones.onPrimaryFixed,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                      child: const Text('Đổi lộ trình'),
                    ),
                  ],
                ),
              ),
              loading: () => const LinearProgressIndicator(
                semanticsLabel: 'Đang đọc mục tiêu',
              ),
              error: (_, _) => const Text('Chưa đọc được mục tiêu học tập.'),
            ),
            const SizedBox(height: 24),
            LearningSection(
              children: [
                Text('Mức ghi nhớ toàn bộ kho', style: heading),
                const SizedBox(height: 10),
                Text(
                  'Đã bắt đầu ${data.started}/${data.points.length} mẫu trong kho hiện có.',
                ),
                const SizedBox(height: 12),
                if (data.points.isNotEmpty)
                  StackedProgressBar(
                    mastered: masteredCount,
                    learning: learningCount,
                    review: reviewCount,
                    fresh: freshCount,
                    semanticsLabel:
                        'Tự đánh giá toàn kho. Đã nắm $masteredCount, đang học $learningCount, cần ôn $reviewCount, mới $freshCount',
                  ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        constraints.maxWidth >= 280 &&
                            MediaQuery.textScalerOf(context).scale(1) <= 1.5
                        ? 2
                        : 1;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final status in [
                          LearningStatus.mastered,
                          LearningStatus.learning,
                          LearningStatus.review,
                          LearningStatus.fresh,
                        ])
                          SizedBox(
                            width:
                                (constraints.maxWidth - 8 * (columns - 1)) /
                                columns,
                            child: _StatusTile(
                              status: status,
                              count: data.withStatus(status).length,
                              selected: selected == status,
                              onTap: () => setState(
                                () => selected = selected == status
                                    ? null
                                    : status,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'Đây là mức bạn tự đánh giá. Chọn một trạng thái để xem các mẫu tương ứng.',
                  style: caption,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (selected != null) ...[
              LearningSection(
                children: [
                  Text(
                    'Các mẫu · ${selected!.label}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (data.withStatus(selected!).isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('Chưa có mẫu ở trạng thái này.'),
                    ),
                  for (final point in data.withStatus(selected!))
                    GrammarEntry(
                      point: point,
                      status: selected!,
                      saved: data.summary.saved.contains(point.id),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            LearningSection(
              children: [
                Text('Thực chiến 7 ngày qua', style: heading),
                const SizedBox(height: 12),
                if (attemptsAsync.hasError)
                  const Text('Chưa đọc được kết quả bài luyện.')
                else if (!hasAttempts ||
                    (attemptsAsync.isLoading && attempts.isEmpty))
                  const LinearProgressIndicator(
                    semanticsLabel: 'Đang đọc kết quả bài luyện',
                  )
                else ...[
                  if (attemptsAsync.isLoading)
                    const Text('Đang cập nhật kết quả…'),
                  if (!hasAccuracyData)
                    Text(
                      attempts.isEmpty
                          ? 'Chưa có dữ liệu để tính tỷ lệ trả lời đúng. Hãy trả lời một câu trong kho luyện tập.'
                          : 'Chưa có dữ liệu để tính tỷ lệ trả lời đúng. Lượt bỏ qua và làm lại được tính riêng.',
                    )
                  else ...[
                    _PracticeMetricRow(
                      icon: Icons.calendar_today_outlined,
                      title: 'Trắc nghiệm và điền từ',
                      subtitle: weekPercent == null
                          ? 'Chưa có câu trả lời lần đầu trong 7 ngày qua.'
                          : 'Đúng ${analytics.last7Days.independentCorrect}/${analytics.last7Days.independentAnswered} câu lần đầu trong 7 ngày qua.',
                      statusText: weekPercent == null
                          ? 'Chưa làm'
                          : '$weekPercent%',
                      colors: colors,
                    ),
                    const SizedBox(height: 8),
                    _PracticeMetricRow(
                      icon: Icons.insights_outlined,
                      title: 'Toàn bộ thời gian',
                      subtitle:
                          'Đúng ${analytics.overall.independentCorrect}/${analytics.overall.independentAnswered} câu lần đầu · Bỏ qua ${analytics.overall.skippedCount} · Làm lại ${analytics.overall.retryCount}',
                      statusText: 'Tổng thể · $allPercent%',
                      colors: colors,
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                Text(
                  'Bài dịch và bài nói chưa hỗ trợ lưu lịch sử.',
                  style: caption,
                ),
              ],
            ),
            const SizedBox(height: 24),
            LearningSection(
              children: [
                Text('Sổ lỗi', style: heading),
                const SizedBox(height: 8),
                if (reviewAsync.hasError)
                  Text('Chưa đọc được lịch ôn.', style: caption)
                else if (reviewAsync.isLoading)
                  Text('Đang đọc lịch ôn…', style: caption),
                if (attemptsAsync.hasError)
                  const Text('Chưa đọc được các lượt làm bài.')
                else if (!hasAttempts)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Đang đọc sổ lỗi',
                  )
                else if (hasErrors) ...[
                  for (final stat
                      in analytics.weakGrammars
                          .where((s) => s.unresolvedWrongCount > 0)
                          .take(3))
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pointById[stat.grammarId]?.pattern ??
                                stat.grammarId,
                            style: type.titleMedium?.copyWith(
                              fontSize: 20,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Sai lần đầu ${stat.wrongIndependentCount}/${stat.totalIndependentCount} lượt${!reviewAsync.hasError && stat.reviewState != null ? ' · ${formatSrsStageLabel(stat.reviewState!.stage)}' : ''}',
                            style: caption,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${stat.unresolvedWrongCount} câu cần ôn',
                              style: type.labelMedium?.copyWith(
                                color: colors.onErrorContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ] else if (!attemptsAsync.isLoading &&
                    !reviewAsync.hasError &&
                    !reviewAsync.isLoading)
                  Text(
                    attempts.isEmpty
                        ? 'Chưa có bài làm đã lưu.'
                        : !hasAccuracyData
                        ? 'Chưa có câu trả lời lần đầu.'
                        : 'Chưa có lỗi cần ôn.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const PracticeHistoryScreen(errorsOnly: true),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: hasErrors
                        ? colors.errorContainer
                        : colors.surfaceContainerHigh,
                    foregroundColor: hasErrors
                        ? colors.onErrorContainer
                        : colors.onSurface,
                  ),
                  icon: const Icon(Icons.rule_outlined),
                  label: Text(
                    hasErrors
                        ? 'Mở sổ lỗi cần ôn (${analytics.unresolvedErrorCount})'
                        : 'Mở sổ lỗi cần ôn',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PracticeHistoryScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.history),
                  label: const Text('Xem lịch sử bài làm'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.status,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final LearningStatus status;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final color = switch (status) {
      LearningStatus.learning => tones.statusLearningFg,
      LearningStatus.review => colors.tertiary,
      _ => learningStatusColor(context, status),
    };

    return Material(
      color: selected ? tones.primaryFixed : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Semantics(
          selected: selected,
          button: true,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      selected ? Icons.check_circle : Icons.radio_button_off,
                      size: 18,
                      color: selected ? tones.onPrimaryFixed : color,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        status.label,
                        style: TextStyle(
                          color: selected ? tones.onPrimaryFixed : color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '$count mẫu',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressSkeleton extends StatelessWidget {
  const _ProgressSkeleton({
    this.controller,
    required this.colors,
    required this.tones,
  });

  final ScrollController? controller;
  final ColorScheme colors;
  final BunlyTones tones;

  @override
  Widget build(BuildContext context) => LearningPage(
    storageKey: 'progress-loading',
    controller: controller,
    children: [
      const PageHeading(
        'Tiến độ học tập',
        'Trạng thái bạn tự đánh giá, tách biệt với kết quả bài luyện.',
      ),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: tones.subtleBorder.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(width: 140, height: 20, highlighted: true),
            const SizedBox(height: 10),
            const FractionallySizedBox(
              widthFactor: 0.72,
              child: SkeletonBox(height: 14),
            ),
            const SizedBox(height: 14),
            const SkeletonBox(height: 12, borderRadius: 12),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 68, height: 14),
                        SizedBox(height: 10),
                        SkeletonBox(width: 48, height: 22),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 68, height: 14),
                        SizedBox(height: 10),
                        SkeletonBox(width: 48, height: 22),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _PracticeMetricRow extends StatelessWidget {
  const _PracticeMetricRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.statusText,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String statusText;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      statusText,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
