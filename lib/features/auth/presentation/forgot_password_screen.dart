import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/auth_repository.dart';
import 'auth_layout.dart';
import '../../../core/theme/app_icons.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestReset(email: _email.text);
      if (!mounted) return;
      context.pushReplacement(Uri(path: '/reset-password', queryParameters: {'email': _email.text.trim().toLowerCase()}).toString());
    } on ApiException catch (e) {
      setState(() => _error = e.displayMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Reset your password',
      subtitle: "Enter your work email. If it belongs to an account, we'll email a 6-digit code.",
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[AuthNotice(_error!), const SizedBox(height: AppSpace.lg)],
          AppTextField(
            label: 'Work email',
            required: true,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: AppIcons.email,
            autofillHints: const [AutofillHints.email],
            validator: (v) => (v == null || !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim())) ? 'Enter a valid email address' : null,
          ),
          const SizedBox(height: AppSpace.xl),
          AppButton(label: 'Send reset code', expand: true, loading: _busy, onPressed: _submit),
        ]),
      ),
    );
  }
}
