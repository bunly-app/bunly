import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_brand.dart';
import '../../../app/providers.dart';
import '../../auth/presentation/auth_screen.dart';
import '../../auth/presentation/reset_password_screen.dart';
import '../../settings/domain/app_settings_repository.dart';
import '../domain/personal_repository.dart';
import 'learning_widgets.dart';
import 'sync_banner.dart' show syncLearningData;

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final name = TextEditingController();
  final goal = TextEditingController();
  final minutes = TextEditingController();
  String level = 'N5';
  bool initialized = false;
  bool _syncing = false;
  String? message;

  Future<void> _syncNow() async {
    if (_syncing) return;
    final learningSync = ref.read(learningSyncProvider);
    final practiceSync = ref.read(practiceSyncProvider);
    if (learningSync == null && practiceSync == null) return;
    setState(() => _syncing = true);
    try {
      final review = await syncLearningData(ref);
      if (mounted) {
        final conflicts = ref.read(noteConflictsProvider).asData?.value;
        final message = review
            ? 'Có thay đổi cần đối chiếu. Dữ liệu vẫn được giữ trên máy.'
            : conflicts != null && conflicts.isNotEmpty
            ? 'Còn ${conflicts.length} xung đột ghi chú trong Sổ học.'
            : 'Đã chạy đồng bộ. Xem trạng thái ghi chú trong Sổ học.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa đồng bộ được. Hãy thử lại.')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    goal.dispose();
    minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final save = ref.watch(learningControllerProvider);
    final connected = ref.watch(configProvider).connected;
    final user = ref.watch(userProvider).valueOrNull;
    final signOut = ref.watch(signOutControllerProvider);
    final pendingSync = connected
        ? ref.watch(pendingSyncProvider)
        : const AsyncData(0);
    final conflictState = connected ? ref.watch(noteConflictsProvider) : null;
    final conflicts = conflictState?.asData?.value.length ?? 0;
    final themePref = ref.watch(themeControllerProvider);
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final hint = type.bodyMedium?.copyWith(color: colors.onSurfaceVariant);
    Widget heading(IconData icon, String title) => Semantics(
      header: true,
      child: Row(
        children: [
          Icon(icon, size: 22, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: type.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ & Cài đặt')),
      body: profile.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Đang đọc hồ sơ'),
        ),
        error: (_, _) => Center(
          child: TextButton.icon(
            onPressed: () => ref.invalidate(profileProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Chưa đọc được hồ sơ. Thử lại'),
          ),
        ),
        data: (p) {
          if (!initialized) {
            name.text = p.displayName;
            goal.text = p.goal;
            minutes.text = '${p.dailyMinutes}';
            level = p.level;
            initialized = true;
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  LearningSection(
                    children: [
                      heading(Icons.school_outlined, 'Hồ sơ học tập'),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final largeText =
                              MediaQuery.textScalerOf(context).scale(16) > 18;
                          final twoColumns = width >= 560 && !largeText;
                          final fieldWidth = twoColumns
                              ? (width - 16) / 2
                              : width;
                          // Let long labels wrap above the input on narrow screens.
                          final separateLabels = largeText || fieldWidth < 272;

                          Widget field(
                            String title,
                            IconData icon,
                            Widget Function(InputDecoration) input, {
                            String? help,
                          }) {
                            final control = input(
                              InputDecoration(
                                labelText: separateLabels ? null : title,
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                prefixIcon: Icon(icon),
                              ),
                            );
                            return SizedBox(
                              width: fieldWidth,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (separateLabels) ...[
                                    ExcludeSemantics(
                                      child: Text(
                                        title,
                                        style: type.titleSmall,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  Semantics(
                                    label: separateLabels ? title : null,
                                    child: control,
                                  ),
                                  if (help != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(help, style: hint),
                                    ),
                                ],
                              ),
                            );
                          }

                          return Wrap(
                            spacing: 16,
                            runSpacing: 12,
                            children: [
                              field(
                                'Tên hiển thị',
                                Icons.badge_outlined,
                                (decoration) => TextField(
                                  controller: name,
                                  maxLength: 100,
                                  decoration: decoration,
                                ),
                              ),
                              field(
                                'Trình độ JLPT',
                                Icons.school_outlined,
                                (decoration) => DropdownButtonFormField<String>(
                                  initialValue: level,
                                  isExpanded: true,
                                  decoration: decoration,
                                  items: ['N5', 'N4']
                                      .map(
                                        (v) => DropdownMenuItem(
                                          value: v,
                                          child: Text(v),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) =>
                                      setState(() => level = v ?? level),
                                ),
                              ),
                              field(
                                'Mục tiêu',
                                Icons.flag_outlined,
                                (decoration) => TextField(
                                  controller: goal,
                                  maxLength: 500,
                                  decoration: decoration,
                                ),
                                help: 'Ví dụ · Đọc truyện ngắn.',
                              ),
                              field(
                                'Phút học',
                                Icons.timer_outlined,
                                (decoration) => TextField(
                                  controller: minutes,
                                  keyboardType: TextInputType.number,
                                  decoration: decoration,
                                ),
                                help: 'Mỗi ngày từ 1 đến 1.440 phút.',
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: save.isLoading
                            ? null
                            : () async {
                                FocusManager.instance.primaryFocus?.unfocus();
                                final ok = await ref
                                    .read(learningControllerProvider.notifier)
                                    .perform(
                                      (useCase) => useCase.saveProfile(
                                        UserProfile(
                                          displayName: name.text,
                                          level: level,
                                          goal: goal.text,
                                          dailyMinutes:
                                              int.tryParse(minutes.text) ?? 0,
                                        ),
                                      ),
                                    );
                                if (mounted && ok) {
                                  setState(
                                    () => message = 'Đã lưu trên thiết bị.',
                                  );
                                }
                              },
                        child: Text(save.isLoading ? 'Đang lưu…' : 'Lưu hồ sơ'),
                      ),
                      if (save.hasError) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              save.error is FormatException
                                  ? (save.error as FormatException).message
                                  : 'Chưa lưu được hồ sơ. Hãy thử lại.',
                              style: TextStyle(color: colors.onErrorContainer),
                            ),
                          ),
                        ),
                      ] else if (message != null && !save.isLoading) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message!,
                              style: TextStyle(
                                color: colors.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  LearningSection(
                    children: [
                      heading(Icons.palette_outlined, 'Cài đặt giao diện'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            key: const ValueKey('theme-chip-system'),
                            avatar: const Icon(
                              Icons.brightness_auto_outlined,
                              size: 16,
                            ),
                            label: const Text('Theo hệ thống'),
                            selected: themePref == AppThemePreference.system,
                            onSelected: (_) => ref
                                .read(themeControllerProvider.notifier)
                                .setPreference(AppThemePreference.system),
                          ),
                          ChoiceChip(
                            key: const ValueKey('theme-chip-light'),
                            avatar: const Icon(
                              Icons.light_mode_outlined,
                              size: 16,
                            ),
                            label: const Text('Sáng'),
                            selected: themePref == AppThemePreference.light,
                            onSelected: (_) => ref
                                .read(themeControllerProvider.notifier)
                                .setPreference(AppThemePreference.light),
                          ),
                          ChoiceChip(
                            key: const ValueKey('theme-chip-dark'),
                            avatar: const Icon(
                              Icons.dark_mode_outlined,
                              size: 16,
                            ),
                            label: const Text('Tối'),
                            selected: themePref == AppThemePreference.dark,
                            onSelected: (_) => ref
                                .read(themeControllerProvider.notifier)
                                .setPreference(AppThemePreference.dark),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Áp dụng ngay',
                        style: type.titleSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Đổi giao diện không tự lưu hồ sơ học tập.',
                        style: hint,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  LearningSection(
                    children: [
                      heading(Icons.sync_outlined, 'Đồng bộ'),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: connected
                                ? colors.secondaryContainer
                                : colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            connected
                                ? 'Chế độ kết nối'
                                : 'Bản demo · Lưu trên thiết bị',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: connected
                                      ? colors.onSecondaryContainer
                                      : colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ),
                      if (connected) ...[
                        const SizedBox(height: 12),
                        Text(
                          pendingSync.hasError
                              ? 'Chưa đọc được hàng đợi đồng bộ'
                              : pendingSync.isLoading
                              ? 'Đang kiểm tra hàng đợi…'
                              : pendingSync.requireValue > 0
                              ? 'Đang chờ đồng bộ (${pendingSync.requireValue})'
                              : conflictState?.hasError == true
                              ? 'Chưa đọc được trạng thái xung đột'
                              : conflictState?.isLoading == true
                              ? 'Đang kiểm tra xung đột…'
                              : conflicts > 0
                              ? 'Cần xử lý xung đột'
                              : 'Không có mục chờ',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: pendingSync.hasError
                                    ? colors.error
                                    : colors.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        if (conflicts > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Có $conflicts xung đột ghi chú trong Sổ học.',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 12),
                      ] else ...[
                        const SizedBox(height: 8),
                        Text(
                          'Dữ liệu học tập và ghi chú được lưu trên thiết bị này.',
                          style: hint,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  LearningSection(
                    children: [
                      Row(
                        children: [
                          const BunlyLogoMark(size: 36, borderRadius: 10),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                connected ? 'Tài khoản' : 'Tài khoản cục bộ',
                                style: type.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (connected) ...[
                        Text(
                          user?.email.isNotEmpty == true
                              ? user!.email
                              : 'Phiên đăng nhập đang hoạt động',
                          style: hint,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 12,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _syncing ? null : _syncNow,
                              icon: _syncing
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.primary,
                                      ),
                                    )
                                  : const Icon(Icons.sync),
                              label: Text(
                                _syncing ? 'Đang đồng bộ…' : 'Đồng bộ ngay',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ResetPasswordScreen(
                                    isRecoveryFlow: false,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.lock_reset_outlined),
                              label: const Text('Đổi mật khẩu'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: signOut.isLoading
                                  ? null
                                  : () async {
                                      final ok = await ref
                                          .read(
                                            signOutControllerProvider.notifier,
                                          )
                                          .submit();
                                      if (!context.mounted) return;
                                      if (ok) {
                                        Navigator.of(
                                          context,
                                        ).popUntil((route) => route.isFirst);
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Chưa thể đăng xuất. Hãy thử lại.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: signOut.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.logout),
                              label: Text(
                                signOut.isLoading
                                    ? 'Đang đăng xuất…'
                                    : 'Đăng xuất',
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          'Xem trước các bước xác thực mà không kết nối máy chủ.',
                          style: hint,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const AuthScreen(previewMode: true),
                            ),
                          ),
                          icon: const Icon(Icons.login_outlined),
                          label: const Text(
                            'Xem trước đăng nhập',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
