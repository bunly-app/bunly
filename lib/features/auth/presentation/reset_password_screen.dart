import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bunly_brand.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_validation.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.isRecoveryFlow,
    this.previewMode = false,
  });

  final bool isRecoveryFlow;
  final bool previewMode;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool hidden = true;
  String? validation;
  bool previewCompleted = false;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    try {
      validatePassword(password.text);
    } on FormatException catch (e) {
      setState(() => validation = e.message);
      return;
    }
    if (password.text != confirmation.text) {
      setState(() => validation = 'Mật khẩu xác nhận chưa khớp.');
      return;
    }
    setState(() => validation = null);
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.previewMode) {
      setState(() => previewCompleted = true);
      return;
    }
    await ref
        .read(updatePasswordControllerProvider.notifier)
        .submit(password.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(updatePasswordControllerProvider);
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final updated = state.valueOrNull == true || previewCompleted;
    final errorMessage =
        validation ??
        (state.hasError
            ? switch (state.error) {
                FormatException e => e.message,
                AuthFailure e => e.message,
                _ => 'Chưa thể cập nhật mật khẩu. Hãy thử lại.',
              }
            : null);

    final type = Theme.of(context).textTheme;
    final mismatch = validation == 'Mật khẩu xác nhận chưa khớp.';
    return Scaffold(
      appBar: widget.isRecoveryFlow ? null : AppBar(),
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
                child: updated
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Center(
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: tones.statusMasteredBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_circle_outline,
                                size: 32,
                                color: tones.statusMasteredFg,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Semantics(
                            header: true,
                            liveRegion: true,
                            child: Text(
                              widget.previewMode
                                  ? 'Mô phỏng hoàn tất'
                                  : 'Mật khẩu đã được cập nhật',
                              textAlign: TextAlign.center,
                              style: type.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.previewMode
                                ? 'Mật khẩu của tài khoản thật không thay đổi.'
                                : 'Bạn có thể tiếp tục học ngay với mật khẩu mới.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () {
                              if (widget.isRecoveryFlow &&
                                  !widget.previewMode) {
                                ref
                                    .read(
                                      updatePasswordControllerProvider.notifier,
                                    )
                                    .finishRecovery();
                              } else {
                                Navigator.of(context).pop();
                              }
                            },
                            child: Text(
                              widget.isRecoveryFlow
                                  ? 'Tiếp tục vào Bunly'
                                  : 'Hoàn tất',
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Center(
                            child: BunlyLogoMark(size: 52, borderRadius: 14),
                          ),
                          const SizedBox(height: 14),
                          Semantics(
                            header: true,
                            child: Text(
                              widget.isRecoveryFlow || widget.previewMode
                                  ? 'Tạo mật khẩu mới'
                                  : 'Đổi mật khẩu',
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
                                      'Xem trước · Thao tác này không đổi mật khẩu thật.',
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
                              'Mật khẩu mới',
                              style: type.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            label: 'Mật khẩu mới',
                            child: TextField(
                              controller: password,
                              enabled: !state.isLoading,
                              obscureText: hidden,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.lock_outline),
                                errorText: !mismatch ? validation : null,
                                errorMaxLines: 5,
                                suffixIcon: IconButton(
                                  tooltip: hidden
                                      ? 'Hiện mật khẩu'
                                      : 'Ẩn mật khẩu',
                                  onPressed: () =>
                                      setState(() => hidden = !hidden),
                                  icon: Icon(
                                    hidden
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (validation == null || mismatch) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Ít nhất 8 ký tự.',
                              style: type.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          ExcludeSemantics(
                            child: Text(
                              'Xác nhận mật khẩu mới',
                              style: type.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            label: 'Xác nhận mật khẩu mới',
                            child: TextField(
                              controller: confirmation,
                              enabled: !state.isLoading,
                              obscureText: hidden,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.newPassword],
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(
                                  Icons.verified_user_outlined,
                                ),
                                errorText: mismatch ? validation : null,
                                errorMaxLines: 5,
                              ),
                            ),
                          ),
                          if (errorMessage != null && validation == null) ...[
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
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: state.isLoading ? null : _submit,
                            child: Text(
                              state.isLoading
                                  ? 'Đang cập nhật…'
                                  : widget.previewMode
                                  ? 'Mô phỏng đổi mật khẩu'
                                  : 'Lưu mật khẩu mới',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          if (widget.isRecoveryFlow && !widget.previewMode) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: state.isLoading
                                  ? null
                                  : () => ref
                                        .read(
                                          updatePasswordControllerProvider
                                              .notifier,
                                        )
                                        .cancelRecovery(),
                              child: const Text('Hủy và quay lại đăng nhập'),
                            ),
                          ],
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
