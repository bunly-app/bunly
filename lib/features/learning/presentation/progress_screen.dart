import '../../practice/domain/tutor_units.dart';
import '../../practice/domain/tutor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../practice/domain/practice_engine.dart';
import '../../practice/domain/practice_storage.dart';
import '../../practice/presentation/practice_history_screen.dart';
import '../domain/personal_repository.dart';
import '../domain/learning_overview.dart';
import '../../practice/presentation/practice_screen.dart';
import 'learning_widgets.dart';
import 'profile_screen.dart';
import 'journey_screen.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  LearningStatus? selected;
  bool allLevels = false;
  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(learningOverviewProvider);
    final profile = ref.watch(profileProvider);
    final attemptsAsync = ref.watch(practiceAttemptsProvider);
    final reviewAsync = ref.watch(reviewStatesProvider);
    final colors = Theme.of(context).colorScheme;

    if ([profile, attemptsAsync, reviewAsync].any((state) => state.hasError)) {
      return LearningError(
        message: 'Chưa đọc được tiến độ.',
        onRetry: () {
          ref.invalidate(profileProvider);
          ref.invalidate(practiceAttemptsProvider);
          ref.invalidate(reviewStatesProvider);
        },
      );
    }
    if ([profile, attemptsAsync, reviewAsync].any((state) => state.isLoading)) {
      return _ProgressSkeleton(controller: widget.scrollController);
    }
    final attempts =
        attemptsAsync.valueOrNull ?? const <PracticeAttemptEntry>[];
    final reviewStates = reviewAsync.valueOrNull ?? const <ReviewStateEntry>[];
    final analytics = computePracticeAnalytics(
      attempts: attempts,
      reviewStates: reviewStates,
      nowUtc: DateTime.now().toUtc(),
    );

    return overview.when(
      loading: () => _ProgressSkeleton(controller: widget.scrollController),
      error: (_, _) => LearningError(
        message: 'Chưa đọc được tiến độ.',
        onRetry: () {
          ref.invalidate(catalogProvider);
          ref.invalidate(learningSummaryProvider);
        },
      ),
      data: (overviewData) {
        final user = profile.requireValue;
        final level = user.level;
        final data = LearningOverview(
          overviewData.points.where(
            (point) => allLevels || point.level == level,
          ),
          overviewData.summary,
        );
        final masteredCount = data.withStatus(LearningStatus.mastered).length;
        final learningCount = data.withStatus(LearningStatus.learning).length;
        final reviewCount = data.withStatus(LearningStatus.review).length;
        final freshCount = data.withStatus(LearningStatus.fresh).length;
        final pointById = <String, GrammarPoint>{
          for (final p in overviewData.points) p.id: p,
        };

        final week = analytics.last7Days;
        final total = analytics.overall;

        return LearningPage(
          storageKey: 'progress',
          controller: widget.scrollController,
          children: [
            LearningHeading(
              'Tiến độ học tập',
              trailing: TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                icon: const Icon(Icons.tune_rounded),
                label: Text('${user.dailyMinutes} phút/ngày'),
              ),
            ),
            if (ref.watch(tutorLessonProvider) != null) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: JourneyButton(),
              ),
              const SizedBox(height: 12),
            ],
            if (ref.watch(tutorProgressProvider).valueOrNull
                case final progress?)
              if (progress.isNotEmpty) ...[
                ExpansionTile(
                  title: Text(
                    'Đã vận dụng ${tutorUnits.where((unit) => progress[unit.id]?.stage == TutorStage.complete).length}/${tutorUnits.length} mẫu',
                  ),
                  subtitle: const Text('Tự đặt câu trong tình huống mới'),
                  children: [
                    for (final unit in tutorUnits)
                      if (pointById[unit.id]?.pattern == unit.pattern &&
                          progress[unit.id] != null)
                        ListTile(
                          title: Text(unit.pattern),
                          trailing: Icon(
                            progress[unit.id]!.stage == TutorStage.complete
                                ? Icons.task_alt
                                : Icons.edit_outlined,
                          ),
                          subtitle: Text(
                            progress[unit.id]!.stage == TutorStage.complete
                                ? 'Đã vận dụng'
                                : unit.prompt(progress[unit.id]!.stage).place,
                          ),
                          onTap: () =>
                              openGrammar(context, pointById[unit.id]!),
                        ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            LearningSection(
              color: colors.secondaryContainer,
              children: [
                Text(
                  'Tự đánh giá',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final all in [false, true])
                      ChoiceChip(
                        label: Text(all ? 'Tất cả cấp độ' : level),
                        selected: all == allLevels,
                        onSelected: (_) => setState(() {
                          allLevels = all;
                          selected = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Đã bắt đầu ${data.started}/${data.points.length} mẫu${allLevels ? '' : ' $level'}',
                ),
                const SizedBox(height: 12),
                if (data.points.isNotEmpty)
                  StackedProgressBar(
                    mastered: masteredCount,
                    learning: learningCount,
                    review: reviewCount,
                    fresh: freshCount,
                    semanticsLabel: 'Số mẫu đã bắt đầu trong kho hiện có',
                  ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        constraints.maxWidth >= 260 &&
                            MediaQuery.textScalerOf(context).scale(1) <= 1.15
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
              ],
            ),
            const SizedBox(height: 16),
            if (selected != null) ...[
              LearningSection(
                children: [
                  Text(
                    'Các mẫu: ${selected!.label}',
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
                Text(
                  'Bài luyện 7 ngày qua',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (week.independentAnswered == 0)
                  const Text('Chưa có bài luyện trong 7 ngày qua.')
                else
                  _PracticeMetricRow(
                    icon: Icons.task_alt,
                    title: 'Đúng ngay lần đầu',
                    subtitle:
                        '${week.independentCorrect}/${week.independentAnswered} câu · Tất cả cấp độ',
                    statusText: '${week.accuracyPercent}%',
                    colors: colors,
                  ),
                if (total.independentAnswered > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Từ trước đến nay · ${total.independentCorrect}/${total.independentAnswered} câu đúng lần đầu',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bỏ qua ${total.skippedCount} · Thử lại ${total.retryCount}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PracticeSetupScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Chọn bài luyện'),
                  ),
                ],
              ],
            ),
            if (analytics.weakGrammars.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Mẫu từng nhầm',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final stat in analytics.weakGrammars.take(3))
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pointById[stat.grammarId]?.pattern ??
                                  'Mẫu chưa tải',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sai lần đầu ${stat.wrongIndependentCount}/${stat.totalIndependentCount} lượt${stat.reviewState != null ? ' · ${formatSrsStageLabel(stat.reviewState!.stage)}' : ''}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      if (stat.unresolvedWrongCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${stat.unresolvedWrongCount} câu sai',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: colors.onErrorContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PracticeHistoryScreen(errorsOnly: true),
                ),
              ),
              style: analytics.unresolvedErrorCount == 0
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.surfaceContainerLow,
                      foregroundColor: colors.primary,
                    )
                  : FilledButton.styleFrom(
                      backgroundColor: colors.errorContainer,
                      foregroundColor: colors.onErrorContainer,
                    ),
              icon: const Icon(Icons.rule_outlined),
              label: Text(
                analytics.unresolvedErrorCount > 0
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
    final color = learningStatusColor(context, status);
    final dotColor = switch (status) {
      LearningStatus.mastered => colors.primaryContainer,
      LearningStatus.learning => tones.primaryFixedDim,
      LearningStatus.review => colors.error,
      LearningStatus.fresh => colors.outlineVariant,
    };

    return Material(
      color: selected
          ? color.withValues(alpha: 0.16)
          : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? color : Colors.transparent,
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                if (selected)
                  Icon(Icons.check_rounded, size: 16, color: color)
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 9),
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    status.label,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: color),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '$count',
                  semanticsLabel: '$count mẫu',
                  style: Theme.of(context).textTheme.titleMedium,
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
  const _ProgressSkeleton({this.controller});
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => LearningPage(
    storageKey: 'progress-loading',
    controller: controller,
    children: const [
      LearningHeading('Tiến độ học tập'),
      LearningSection(
        children: [
          SkeletonBox(height: 24, width: 130),
          SizedBox(height: 16),
          SkeletonBox(height: 36),
          SizedBox(height: 16),
          SkeletonBox(height: 12),
          SizedBox(height: 16),
          SkeletonBox(height: 108),
        ],
      ),
      SizedBox(height: 16),
      SkeletonBox(height: 132, borderRadius: 16),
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
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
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
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
