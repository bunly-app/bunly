import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/auth_screen.dart';
import '../features/auth/presentation/reset_password_screen.dart';
import 'app_shell.dart';
import 'bunly_brand.dart';
import 'bunly_theme.dart';
import 'providers.dart';

class BunlyApp extends ConsumerStatefulWidget {
  const BunlyApp({super.key});

  @override
  ConsumerState<BunlyApp> createState() => _BunlyAppState();
}

class _BunlyAppState extends ConsumerState<BunlyApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(japanesePacksControllerProvider.notifier).ensureAll(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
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
      builder: const bool.fromEnvironment('BUNLY_WORLD_CHECK')
          ? (context, child) => Banner(
              message: 'TEST',
              location: BannerLocation.topEnd,
              child: child,
            )
          : null,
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
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BunlyWordmark(),
                const SizedBox(height: 24),
                if (!_slow) ...[
                  const CircularProgressIndicator(strokeWidth: 3),
                  const SizedBox(height: 16),
                  const Text('Đang khôi phục phiên học…'),
                ] else ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Kiểm tra phiên làm việc mất nhiều thời gian hơn dự kiến',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Ghi chú và bài học vẫn được giữ trên máy.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: widget.onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử kết nối lại'),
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
                  const BunlyBrand(),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: tones.subtleBorder.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.error_outline,
                            color: colors.onErrorContainer,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Chưa đọc được phiên đăng nhập. Bạn có thể thử lại.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Thử khôi phục phiên'),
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
