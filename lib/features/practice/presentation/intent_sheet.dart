import 'package:flutter/material.dart' hide Intent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/intent_coach.dart';
import '../../grammar/presentation/listen_button.dart';

Future<void> showIntentSheet(BuildContext context, int choice) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _IntentSheet(initialChoice: choice),
    );

class _IntentSheet extends ConsumerStatefulWidget {
  const _IntentSheet({required this.initialChoice});
  final int initialChoice;

  @override
  ConsumerState<_IntentSheet> createState() => _IntentSheetState();
}

class _IntentSheetState extends ConsumerState<_IntentSheet> {
  late int choice = widget.initialChoice;
  IntentPair pair = IntentPair.photo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final photo = pair == IntentPair.photo;
    final result = ref.watch(intentCoachProvider).explain(pair, choice);
    final self = result.intent == Intent.permission;
    final actor = self
        ? 'Bạn'
        : photo
        ? 'Nhân viên'
        : 'Bạn cùng lớp';
    final verb = photo ? 'chụp ảnh' : 'mở cửa sổ';
    final translation = photo
        ? self
              ? 'Tôi chụp ảnh được không?'
              : 'Anh chị chụp ảnh giúp tôi nhé.'
        : self
        ? 'Mình mở cửa sổ được không?'
        : 'Bạn mở cửa sổ giúp mình được không?';

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    photo ? 'Ở bảo tàng' : 'Trong lớp học',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              pair.stem,
              textAlign: TextAlign.center,
              locale: const Locale('ja'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in [1, 0])
                  ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    avatar: Icon(
                      choice == i ? Icons.check_rounded : Icons.circle_outlined,
                      size: 16,
                      color: choice == i
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                    label: Text(
                      i == 1 ? pair.second : pair.first,
                      locale: const Locale('ja'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: i == choice,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => choice = i),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Icon(
                        self
                            ? Icons.person_outline_rounded
                            : photo
                            ? Icons.support_agent_rounded
                            : Icons.people_outline_rounded,
                        size: 32,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$actor $verb',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('“$translation”', textAlign: TextAlign.center),
                      ListenButton(pair.sentence(choice), expanded: true),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              result.fromModel
                  ? 'Phân loại bằng mô hình trên máy'
                  : 'Đối chiếu với đáp án mẫu',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (photo)
              OutlinedButton(
                onPressed: () => setState(() => pair = IntentPair.window),
                child: const Text('Thử trong lớp học'),
              )
            else
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Trở lại bài học'),
              ),
          ],
        ),
      ),
    );
  }
}
