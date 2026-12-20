import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/learning_sync.dart';

// Keep practice independent of personal records held for reconciliation.
Future<bool> syncLearningData(WidgetRef ref) async {
  final learning = ref.read(learningSyncProvider);
  final practice = ref.read(practiceSyncProvider);
  var needsReview = false;
  try {
    await learning?.run();
  } on SyncReviewRequired {
    needsReview = true;
  }
  if (ref.context.mounted &&
      practice != null &&
      identical(practice, ref.read(practiceSyncProvider))) {
    await practice.run();
    if (ref.context.mounted) ref.invalidate(cachedQuestionsProvider);
  }
  if (ref.context.mounted) ref.invalidate(analysisQuotaProvider);
  return needsReview;
}

class SyncBanner extends ConsumerStatefulWidget {
  const SyncBanner({super.key});
  @override
  ConsumerState<SyncBanner> createState() => _SyncBannerState();
}

class _SyncBannerState extends ConsumerState<SyncBanner>
    with WidgetsBindingObserver {
  Timer? timer;
  Timer? _debounceTimer;
  bool loading = false;
  bool failed = false;
  bool needsReview = false;
  bool _rerunRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => run());
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final pending = ref.read(pendingSyncProvider).valueOrNull ?? 0;
      if (failed || pending > 0) run();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    _debounceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) run();
  }

  void _schedulePendingSync() {
    if (!mounted) return;
    if (loading) {
      _rerunRequested = true;
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) unawaited(run());
    });
  }

  Future<void> run() async {
    if (!mounted) return;
    if (loading) {
      _rerunRequested = true;
      return;
    }
    _debounceTimer?.cancel();
    final learningSync = ref.read(learningSyncProvider);
    final practiceSync = ref.read(practiceSyncProvider);
    if (learningSync == null && practiceSync == null) return;
    setState(() {
      loading = true;
      failed = false;
    });
    var hadError = false;
    try {
      final review = await syncLearningData(ref);
      if (mounted) needsReview = review;
    } catch (_) {
      hadError = true;
      if (mounted) {
        setState(() => failed = true);
      }
    } finally {
      final shouldRerun = _rerunRequested && !hadError;
      _rerunRequested = false;
      if (mounted) setState(() => loading = false);
      if (shouldRerun && mounted) {
        unawaited(run());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch keeps workers alive while this screen is mounted.
    ref.watch(learningSyncProvider);
    ref.watch(practiceSyncProvider);
    ref.listen<AsyncValue<int>>(pendingSyncProvider, (previous, next) {
      final nextCount = next.valueOrNull ?? 0;
      final prevCount = previous?.valueOrNull;
      if (nextCount > 0 && (prevCount == null || nextCount > prevCount)) {
        _schedulePendingSync();
      }
    });
    final pending = ref.watch(pendingSyncProvider);
    final conflictState = ref.watch(noteConflictsProvider);
    final conflicts = conflictState.valueOrNull ?? const [];
    final hasConflict = conflicts.isNotEmpty;
    final count = pending.asData?.value;
    final review = needsReview && count != null && count > 0;
    final hasError =
        pending.hasError || conflictState.hasError || failed || review;
    if (!loading &&
        !hasError &&
        !hasConflict &&
        (count == null || count == 0)) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    final foreground = hasError
        ? colors.onErrorContainer
        : hasConflict
        ? colors.onTertiaryContainer
        : colors.onSurfaceVariant;
    final messages = <String>[
      if (hasConflict) 'Có ${conflicts.length} xung đột ghi chú trong Sổ học',
      if (loading) 'Đang tự đồng bộ…',
      if (failed) 'Chưa đồng bộ được. Chạm để thử lại.',
      if (review && !loading)
        'Một số thay đổi cần đối chiếu. Dữ liệu vẫn được giữ trên máy.',
      if (pending.hasError)
        'Chưa đọc được hàng đợi đồng bộ.'
      else if (count != null && count > 0 && !loading)
        'Đang chờ đồng bộ ($count)',
      if (conflictState.hasError) 'Chưa đọc được trạng thái xung đột ghi chú.',
      if (!loading && !failed) 'Chạm để đồng bộ ngay',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .28,
        ),
        child: Material(
          color: hasError
              ? colors.errorContainer
              : hasConflict
              ? colors.tertiaryContainer
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: loading
                ? null
                : () {
                    if (pending.hasError) ref.invalidate(pendingSyncProvider);
                    if (conflictState.hasError) {
                      ref.invalidate(noteConflictsProvider);
                    }
                    run();
                  },
            child: SingleChildScrollView(
              primary: false,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    if (loading)
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    else
                      Icon(
                        hasError
                            ? Icons.cloud_off_outlined
                            : hasConflict
                            ? Icons.merge_type_rounded
                            : Icons.cloud_upload_outlined,
                        size: 20,
                        color: foreground,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        button: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final message in messages)
                              Text(
                                message,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: foreground,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (hasError)
                      Icon(
                        Icons.refresh,
                        size: 16,
                        color: colors.onErrorContainer,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
