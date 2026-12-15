import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../data/auth_repository.dart';
import 'auth_layout.dart';
import '../../../core/theme/app_icons.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.email});
  final String email;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await ref.read(authRepositoryProvider).resetPassword(email: _email.text, code: _code.text, password: _password.text, confirm: _confirm.text);
      if (!mounted) return;
      Toast.success(context, msg ?? 'Password updated. Sign in with your new password.');
      context.go('/login');
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).requestReset(email: _email.text);
      if (mounted) Toast.show(context, 'If that account exists, a new code is on its way.');
    } on ApiException catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Enter your code',
      subtitle: 'Check your email for the 6-digit code, then choose a new password.',
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[AuthNotice(_error!), const SizedBox(height: AppSpace.lg)],
          AppTextField(label: 'Work email', required: true, controller: _email, keyboardType: TextInputType.emailAddress, prefixIcon: AppIcons.email),
          const SizedBox(height: AppSpace.lg),
          AppTextField(
            label: 'Verification code',
            required: true,
            controller: _code,
            keyboardType: TextInputType.number,
            prefixIcon: AppIcons.pinCode,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            validator: (v) => (v == null || !RegExp(r'^\d{6}$').hasMatch(v)) ? 'The code is 6 digits' : null,
            suffix: TextButton(onPressed: _resending ? null : _resend, child: Text(_resending ? 'Sending…' : 'Resend')),
          ),
          const SizedBox(height: AppSpace.lg),
          AppTextField(
            label: 'New password',
            required: true,
            controller: _password,
            obscure: true,
            prefixIcon: AppIcons.lock,
            autofillHints: const [AutofillHints.newPassword],
            validator: (v) => PasswordRules.strong(v ?? '') ? null : 'Use a stronger password',
          ),
          const SizedBox(height: AppSpace.sm),
          PasswordChecklist(_password.text),
          const SizedBox(height: AppSpace.md),
          AppTextField(
            label: 'Confirm new password',
            required: true,
            controller: _confirm,
            obscure: true,
            prefixIcon: AppIcons.lock,
            validator: (v) => v == _password.text ? null : 'Passwords do not match',
          ),
          const SizedBox(height: AppSpace.xl),
          AppButton(label: 'Update password', expand: true, loading: _busy, onPressed: _submit),
        ]),
      ),
    );
  }
}
