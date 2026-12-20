import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_brand.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../domain/auth_failure.dart';

enum EmailVerificationNextAction { signIn, editEmail }

class EmailVerificationScreen extends ConsumerWidget {
  const EmailVerificationScreen({
    super.key,
    required this.email,
    this.previewMode = false,
  });

  final String email;
  final bool previewMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(emailVerificationControllerProvider);
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final displayEmail = email.trim().isEmpty
        ? 'hocvien@bunly.edu.vn'
        : email.trim();

    final errorMessage = state.hasError
        ? switch (state.error) {
            FormatException e => e.message,
            AuthFailure e => e.message,
            _ => 'Chưa thể gửi lại email xác nhận lúc này. Vui lòng thử lại.',
          }
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Xác nhận email')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tones.subtleBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: colors.secondaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.mark_email_unread_outlined,
                              size: 32,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                          const Positioned(
                            right: -4,
                            bottom: -4,
                            child: BunlyLogoMark(size: 26, borderRadius: 8),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      child: Text(
                        'Kiểm tra hộp thư của bạn',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (previewMode) ...[
                      Text(
                        'Xem trước · Không gửi email thật.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.alternate_email,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: SelectableText(
                                displayEmail,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Mở thư từ Bunly và nhấn vào liên kết xác nhận. Sau đó, quay lại đây để đăng nhập.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Nếu chưa thấy thư, hãy kiểm tra thư mục spam.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: state.isLoading
                          ? null
                          : () => Navigator.of(
                              context,
                            ).pop(EmailVerificationNextAction.signIn),
                      child: Text(
                        previewMode
                            ? 'Về đăng nhập'
                            : 'Đã xác nhận — Đến đăng nhập',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            errorMessage,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ),
                    ],
                    if (!previewMode &&
                        !state.hasError &&
                        state.valueOrNull != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            state.valueOrNull!,
                            style: TextStyle(
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: state.isLoading
                          ? null
                          : () {
                              if (previewMode) {
                                ScaffoldMessenger.of(context)
                                  ..clearSnackBars()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Xem trước · Không gửi email thật.',
                                      ),
                                    ),
                                  );
                                return;
                              }
                              ref
                                  .read(
                                    emailVerificationControllerProvider
                                        .notifier,
                                  )
                                  .resend(displayEmail);
                            },
                      icon: state.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_outlined),
                      label: Text(
                        state.isLoading
                            ? 'Đang gửi lại…'
                            : 'Gửi lại email xác nhận',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: state.isLoading
                          ? null
                          : () => Navigator.of(
                              context,
                            ).pop(EmailVerificationNextAction.editEmail),
                      child: const Text('Sửa địa chỉ email'),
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
