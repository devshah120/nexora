import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../data/auth_repository.dart';
import 'auth_layout.dart';
import '../../../core/theme/app_icons.dart';

/// Used both voluntarily (Profile) and when the backend requires it
/// (a temporary password: `mustChangePassword`).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _current.dispose();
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
      final msg = await ref.read(authRepositoryProvider).changePassword(current: _current.text, password: _password.text, confirm: _confirm.text);
      await ref.read(sessionProvider.notifier).reload();
      if (!mounted) return;
      Toast.success(context, msg ?? 'Password changed.');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final forced = ref.watch(meProvider)?.mustChangePassword ?? false;
    return AuthLayout(
      showBack: !forced,
      title: forced ? 'Set your password' : 'Change password',
      subtitle: forced
          ? 'You signed in with a temporary password. Choose your own to continue.'
          : 'Changing it signs you out on every other device.',
      footer: forced ? Center(child: TextButton(onPressed: () => ref.read(sessionProvider.notifier).signOut(), child: const Text('Sign out'))) : null,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[AuthNotice(_error!), const SizedBox(height: AppSpace.lg)],
          AppTextField(
            label: forced ? 'Temporary password' : 'Current password',
            required: true,
            controller: _current,
            obscure: true,
            prefixIcon: AppIcons.lock,
            autofillHints: const [AutofillHints.password],
            validator: (v) => (v == null || v.isEmpty) ? 'Enter your current password' : null,
          ),
          const SizedBox(height: AppSpace.lg),
          AppTextField(
            label: 'New password',
            required: true,
            controller: _password,
            obscure: true,
            prefixIcon: AppIcons.key,
            autofillHints: const [AutofillHints.newPassword],
            validator: (v) {
              if (!PasswordRules.strong(v ?? '')) return 'Use a stronger password';
              if (v == _current.text) return 'Choose a password different from your current one';
              return null;
            },
          ),
          const SizedBox(height: AppSpace.sm),
          PasswordChecklist(_password.text),
          const SizedBox(height: AppSpace.md),
          AppTextField(
            label: 'Confirm new password',
            required: true,
            controller: _confirm,
            obscure: true,
            prefixIcon: AppIcons.key,
            validator: (v) => v == _password.text ? null : 'Passwords do not match',
          ),
          const SizedBox(height: AppSpace.xl),
          AppButton(label: 'Save password', expand: true, loading: _busy, onPressed: _submit),
        ]),
      ),
    );
  }
}
