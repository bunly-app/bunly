import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_brand.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_validation.dart';
import 'auth_controller.dart';
import 'email_verification_screen.dart';
import 'forgot_password_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.initialRegister = false,
    this.previewMode = false,
  });

  final bool initialRegister;
  final bool previewMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  late bool register;
  bool hidden = true;
  String? validation;
  String? previewNotice;

  @override
  void initState() {
    super.initState();
    register = widget.initialRegister;
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> _openVerification(String rawEmail) async {
    final normalized = rawEmail.trim();
    final action = await Navigator.of(context)
        .push<EmailVerificationNextAction>(
          MaterialPageRoute<EmailVerificationNextAction>(
            builder: (_) => EmailVerificationScreen(
              email: normalized,
              previewMode: widget.previewMode,
            ),
          ),
        );
    if (!mounted) return;
    if (action == EmailVerificationNextAction.signIn) {
      setState(() {
        register = false;
        validation = null;
        previewNotice = null;
      });
    } else if (action == EmailVerificationNextAction.editEmail) {
      setState(() {
        register = true;
        validation = null;
        previewNotice = null;
      });
    }
  }

  Future<void> _submit() async {
    if (register && password.text != confirmation.text) {
      setState(() {
        validation = 'Mật khẩu xác nhận chưa khớp.';
        previewNotice = null;
      });
      return;
    }
    if (widget.previewMode) {
      try {
        final normalized = normalizeAndValidateEmail(email.text);
        validatePassword(password.text);
        setState(() {
          validation = null;
          previewNotice = null;
        });
        FocusManager.instance.primaryFocus?.unfocus();
        if (register) {
          await _openVerification(normalized);
        } else {
          setState(
            () => previewNotice =
                'Mô phỏng đăng nhập. Dữ liệu hợp lệ, bạn chưa đăng nhập vào tài khoản thật.',
          );
        }
      } on FormatException catch (e) {
        setState(() {
          validation = e.message;
          previewNotice = null;
        });
      }
      return;
    }

    setState(() {
      validation = null;
      previewNotice = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    final outcome = await ref
        .read(authControllerProvider.notifier)
        .submit(email.text, password.text, register: register);
    if (!mounted) return;
    if (outcome == AuthSubmitOutcome.needsConfirmation) {
      await _openVerification(email.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final authError = state.error;
    final needsConfirmationPrompt =
        authError is AuthFailure &&
        authError.kind == AuthFailureKind.emailNotConfirmed;
    final errorMessage =
        validation ??
        (state.hasError
            ? switch (authError) {
                FormatException e => e.message,
                AuthFailure e => e.message,
                _ =>
                  'Không thể xác thực. Kiểm tra tài khoản, xác nhận email và kết nối mạng.',
              }
            : null);

    final type = Theme.of(context).textTheme;
    // The existing validators return messages without a field identifier.
    final emailError = errorMessage == 'Nhập địa chỉ email hợp lệ.';
    final passwordError = errorMessage == 'Mật khẩu cần ít nhất 8 ký tự.';
    final confirmationError =
        register && validation == 'Mật khẩu xác nhận chưa khớp.';

    return Scaffold(
      appBar: widget.previewMode ? AppBar() : null,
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
                    const Center(
                      child: BunlyLogoMark(size: 52, borderRadius: 14),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        register ? 'Tạo tài khoản' : 'Đăng nhập',
                        textAlign: TextAlign.center,
                        style: type.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (widget.previewMode) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              size: 20,
                              color: colors.onSecondaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Xem trước · Chưa kết nối máy chủ',
                                style: type.labelMedium?.copyWith(
                                  color: colors.onSecondaryContainer,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ExcludeSemantics(
                      child: Text(
                        'Email',
                        style: type.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label: 'Email',
                      child: TextField(
                        controller: email,
                        enabled: !state.isLoading,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          hintText: 'hocvien@bunly.edu.vn',
                          prefixIcon: const Icon(Icons.mail_outline),
                          errorText: emailError ? errorMessage : null,
                          errorMaxLines: 5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ExcludeSemantics(
                      child: Text(
                        'Mật khẩu',
                        style: type.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label: 'Mật khẩu',
                      child: TextField(
                        controller: password,
                        enabled: !state.isLoading,
                        obscureText: hidden,
                        textInputAction: register
                            ? TextInputAction.next
                            : TextInputAction.done,
                        autofillHints: [
                          register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        onSubmitted: register ? null : (_) => _submit(),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.lock_outline),
                          errorText: passwordError ? errorMessage : null,
                          errorMaxLines: 5,
                          suffixIcon: IconButton(
                            tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (register) ...[
                      if (!passwordError) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Ít nhất 8 ký tự. Bạn có thể dán mật khẩu.',
                          style: type.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ExcludeSemantics(
                        child: Text(
                          'Xác nhận mật khẩu',
                          style: type.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        label: 'Xác nhận mật khẩu',
                        child: TextField(
                          controller: confirmation,
                          enabled: !state.isLoading,
                          obscureText: hidden,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            errorText: confirmationError ? errorMessage : null,
                            errorMaxLines: 5,
                            prefixIcon: const Icon(
                              Icons.verified_user_outlined,
                            ),
                            suffixIcon: IconButton(
                              tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                              onPressed: () => setState(() => hidden = !hidden),
                              icon: Icon(
                                hidden
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else
                      Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: state.isLoading
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ForgotPasswordScreen(
                                      initialEmail: email.text.trim(),
                                      previewMode: widget.previewMode,
                                    ),
                                  ),
                                ),
                          child: Container(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Quên mật khẩu?',
                              style: type.titleSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (errorMessage != null &&
                        !emailError &&
                        !passwordError &&
                        !confirmationError) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: colors.onErrorContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      errorMessage,
                                      style: TextStyle(
                                        color: colors.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (needsConfirmationPrompt) ...[
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () => _openVerification(email.text),
                                icon: const Icon(
                                  Icons.mark_email_unread_outlined,
                                ),
                                label: const Text(
                                  'Mở hướng dẫn xác nhận email',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (errorMessage == null &&
                        (state.valueOrNull != null ||
                            previewNotice != null)) ...[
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
                            previewNotice ?? state.valueOrNull!,
                            style: TextStyle(
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: state.isLoading ? null : _submit,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (state.isLoading) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              state.isLoading
                                  ? 'Đang xử lý…'
                                  : register
                                  ? 'Đăng ký'
                                  : 'Đăng nhập',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: state.isLoading
                          ? null
                          : () {
                              ref
                                  .read(authControllerProvider.notifier)
                                  .clearFeedback();
                              setState(() {
                                register = !register;
                                validation = null;
                                previewNotice = null;
                              });
                            },
                      child: Text(
                        register
                            ? 'Đã có tài khoản? Đăng nhập'
                            : 'Tạo tài khoản mới',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (register)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Trên thiết bị này, mỗi tài khoản có dữ liệu học tập và ghi chú riêng.',
                          textAlign: TextAlign.center,
                          style: type.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (widget.previewMode)
                      TextButton.icon(
                        onPressed: () => _openVerification(
                          email.text.trim().isEmpty
                              ? 'hocvien@bunly.edu.vn'
                              : email.text.trim(),
                        ),
                        icon: const Icon(
                          Icons.mark_email_unread_outlined,
                          size: 18,
                        ),
                        label: const Text(
                          'Xem bước xác nhận email',
                          textAlign: TextAlign.center,
                        ),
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
