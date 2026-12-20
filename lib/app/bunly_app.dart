import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/auth_screen.dart';
import '../features/auth/presentation/reset_password_screen.dart';
import 'app_shell.dart';
import 'bunly_brand.dart';
import 'bunly_theme.dart';
import 'providers.dart';

class BunlyApp extends ConsumerWidget {
  const BunlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(userProvider);
    final recovering = ref.watch(passwordRecoveryProvider).valueOrNull ?? false;
    final themeMode = ref.watch(themeModeProvider);
    final user = session.valueOrNull;
    return MaterialApp(
      // Replacing the navigator removes private detail routes on account changes.
      key: ValueKey(
        '${ref.watch(configProvider).namespace}:${user?.id ?? 'signed-out'}:$recovering',
      ),
      title: 'Bunly',
      debugShowCheckedModeBanner: false,
      theme: bunlyTheme(Brightness.light),
      darkTheme: bunlyTheme(Brightness.dark),
      themeMode: themeMode,
      home: session.when(
        data: (user) {
          if (user == null) return const AuthScreen();
          if (recovering) {
            return const ResetPasswordScreen(isRecoveryFlow: true);
          }
          return const AppShell();
        },
        loading: () =>
            _SessionLoadingScreen(onRetry: () => ref.invalidate(userProvider)),
        error: (_, _) =>
            _SessionErrorScreen(onRetry: () => ref.invalidate(userProvider)),
      ),
    );
  }
}

class _SessionLoadingScreen extends StatefulWidget {
  const _SessionLoadingScreen({required this.onRetry});
  final VoidCallback onRetry;

  @override
  State<_SessionLoadingScreen> createState() => _SessionLoadingScreenState();
}

class _SessionLoadingScreenState extends State<_SessionLoadingScreen> {
  Timer? _slowTimer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: _slow
                  ? _SlowRestoreCard(
                      colors: colors,
                      tones: tones,
                      onRetry: () {
                        setState(() => _slow = false);
                        _slowTimer?.cancel();
                        _slowTimer = Timer(const Duration(seconds: 5), () {
                          if (mounted) setState(() => _slow = true);
                        });
                        widget.onRetry();
                      },
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BunlyLogoMark(size: 68, borderRadius: 18),
                        const SizedBox(height: 24),
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            'Đang mở Bunly…',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const ExcludeSemantics(
                          child: CircularProgressIndicator(),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Đang khôi phục phiên học…',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        _StatusPill(
                          icon: Icons.verified_user_outlined,
                          label: 'Bảo mật thiết bị',
                          background: colors.surfaceContainer,
                          foreground: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlowRestoreCard extends StatelessWidget {
  const _SlowRestoreCard({
    required this.colors,
    required this.tones,
    required this.onRetry,
  });

  final ColorScheme colors;
  final BunlyTones tones;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const BunlyLogoMark(size: 56, borderRadius: 16),
      const SizedBox(height: 24),
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          'Kiểm tra phiên làm việc mất nhiều thời gian hơn dự kiến',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Bunly vẫn đang chờ phản hồi. Bạn có thể chờ thêm hoặc thử lại.',
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Thử kết nối lại'),
        ),
      ),
      const SizedBox(height: 24),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: tones.subtleBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NGUYÊN TẮC BẢO VỆ PHIÊN',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.shield_outlined, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bộ nhớ cục bộ an toàn',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Thử lại không xóa ghi chú trên máy. Mỗi tài khoản có dữ liệu học tập riêng.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SessionErrorScreen extends StatelessWidget {
  const _SessionErrorScreen({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BunlyLogoMark(size: 56, borderRadius: 16),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: tones.subtleBorder),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: colors.error,
                          size: 32,
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            'Chưa đọc được phiên đăng nhập',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Thử lại'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: foreground),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
