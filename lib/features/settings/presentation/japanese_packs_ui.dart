import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../domain/japanese_packs.dart';

String _percentLabel(double progress) =>
    '${(progress.clamp(0.0, 1.0) * 100).round()}%';

String _packSummary(String name, JapanesePackProgress pack) =>
    switch (pack.status) {
      JapanesePackStatus.checking => '$name (đang kiểm tra…)',
      JapanesePackStatus.downloading =>
        pack.progress != null
            ? '$name (${_percentLabel(pack.progress!)})'
            : '$name (đang tải…)',
      JapanesePackStatus.installing => '$name (đang giải nén…)',
      JapanesePackStatus.failed => '$name (chưa tải được)',
      JapanesePackStatus.ready => '$name (đã cài)',
      JapanesePackStatus.idle => '$name (chờ cài)',
      JapanesePackStatus.unsupported => name,
    };

String _statusBadge(JapanesePackProgress pack) => switch (pack.status) {
  JapanesePackStatus.ready => 'Đã cài đặt',
  JapanesePackStatus.checking => 'Đang kiểm tra…',
  JapanesePackStatus.downloading =>
    pack.progress != null
        ? 'Đang tải ${_percentLabel(pack.progress!)}'
        : 'Đang tải…',
  JapanesePackStatus.installing => 'Đang giải nén…',
  JapanesePackStatus.failed => 'Chưa cài đặt',
  JapanesePackStatus.idle => 'Chưa cài đặt',
  JapanesePackStatus.unsupported => 'Không hỗ trợ',
};

class JapanesePacksBanner extends ConsumerWidget {
  const JapanesePacksBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(japanesePacksControllerProvider);
    if (!packs.isSupported ||
        packs.bannerDismissed ||
        (!packs.anyWorking && !packs.anyFailed)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final working = packs.anyWorking;

    final details = <String>[
      if (packs.handwriting.isWorking ||
          packs.handwriting.status == JapanesePackStatus.failed)
        _packSummary('Viết tay', packs.handwriting),
      if (packs.speech.isWorking ||
          packs.speech.status == JapanesePackStatus.failed)
        _packSummary('Nhận giọng', packs.speech),
    ];

    final progressValue =
        packs.speech.status == JapanesePackStatus.downloading &&
            packs.speech.progress != null
        ? packs.speech.progress!.clamp(0.0, 1.0)
        : null;

    final bg = working ? colors.secondaryContainer : colors.errorContainer;
    final fg = working ? colors.onSecondaryContainer : colors.onErrorContainer;

    return Padding(
      key: const ValueKey('japanese-packs-banner'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      working
                          ? Icons.downloading_rounded
                          : Icons.cloud_off_rounded,
                      size: 20,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          working
                              ? 'Đang tự động cài gói tiếng Nhật'
                              : 'Chưa cài đủ gói tiếng Nhật',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            details.join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: fg,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ẩn thông báo',
                    icon: Icon(Icons.close, size: 18, color: fg),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => ref
                        .read(japanesePacksControllerProvider.notifier)
                        .dismissBanner(),
                  ),
                ],
              ),
              if (!working) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const ValueKey('japanese-packs-retry'),
                    onPressed: () => ref
                        .read(japanesePacksControllerProvider.notifier)
                        .retryMissing(),
                    style: TextButton.styleFrom(
                      foregroundColor: fg,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('Thử lại'),
                  ),
                ),
              ],
              if (working) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progressValue,
                  borderRadius: BorderRadius.circular(8),
                  color: colors.primary,
                  backgroundColor: fg.withValues(alpha: 0.16),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class JapanesePacksSection extends ConsumerWidget {
  const JapanesePacksSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(japanesePacksControllerProvider);
    if (!packs.isSupported) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LearningSection(
        children: [
          Row(
            children: [
              Icon(Icons.translate_rounded, size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gói dữ liệu tiếng Nhật trên máy',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PackRow(
            rowKey: const ValueKey('pack-status-handwriting'),
            icon: Icons.gesture_rounded,
            title: 'Viết tay tiếng Nhật',
            pack: packs.handwriting,
          ),
          const SizedBox(height: 10),
          _PackRow(
            rowKey: const ValueKey('pack-status-speech'),
            icon: Icons.mic_none_rounded,
            title: 'Nhận giọng tiếng Nhật',
            pack: packs.speech,
          ),
          if (!packs.allReady && !packs.anyWorking) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => ref
                  .read(japanesePacksControllerProvider.notifier)
                  .retryMissing(),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Cài đặt gói còn thiếu'),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Chỉ cần mạng một lần để tải gói. Nhận dạng viết tay và giọng nói xử lý hoàn toàn trên máy.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PackRow extends StatelessWidget {
  const _PackRow({
    required this.rowKey,
    required this.icon,
    required this.title,
    required this.pack,
  });

  final Key rowKey;
  final IconData icon;
  final String title;
  final JapanesePackProgress pack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final badgeBg = pack.isReady
        ? colors.secondaryContainer
        : pack.status == JapanesePackStatus.failed
        ? colors.errorContainer
        : colors.surfaceContainerHigh;
    final badgeFg = pack.isReady
        ? colors.onSecondaryContainer
        : pack.status == JapanesePackStatus.failed
        ? colors.onErrorContainer
        : colors.onSurfaceVariant;

    return Column(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: colors.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _statusBadge(pack),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (pack.isWorking) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value:
                pack.status == JapanesePackStatus.downloading &&
                    pack.progress != null
                ? pack.progress!.clamp(0.0, 1.0)
                : null,
            borderRadius: BorderRadius.circular(6),
          ),
        ] else if (pack.errorMessage != null) ...[
          const SizedBox(height: 4),
          Text(
            pack.errorMessage!,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
          ),
        ],
      ],
    );
  }
}
