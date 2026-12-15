import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/storage/secure_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import 'auth_layout.dart';
import '../../../core/theme/app_icons.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(secureStoreProvider).read(SecureStore.kLastEmail).then((v) {
      if (v != null && mounted && _email.text.isEmpty) setState(() => _email.text = v);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).signIn(email: _email.text, password: _password.text, remember: _remember);
      // The router takes over once the session is signed in.
    } on ApiException catch (e) {
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _messageFor(ApiException e) => switch (e.code) {
        'INVALID_CREDENTIALS' => 'That email and password don\'t match an account.',
        'ACCOUNT_NOT_VERIFIED' => 'This account isn\'t verified yet. Use the code sent to your email on the NEXORA web app to finish setting it up.',
        _ => e.displayMessage,
      };

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final notice = session is SignedOut ? session.notice : null;

    return AuthLayout(
      title: 'Sign in',
      subtitle: 'Use your NEXORA work account.',
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) ...[AuthNotice(_error!), const SizedBox(height: AppSpace.lg)] else if (notice != null) ...[AuthNotice(notice, error: false), const SizedBox(height: AppSpace.lg)],
            AppTextField(
              label: 'Work email',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              prefixIcon: AppIcons.email,
              validator: (v) => (v == null || !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim())) ? 'Enter a valid email address' : null,
            ),
            const SizedBox(height: AppSpace.lg),
            AppTextField(
              label: 'Password',
              controller: _password,
              obscure: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              prefixIcon: AppIcons.lock,
              onSubmitted: (_) => _submit(),
              validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
            const SizedBox(height: AppSpace.sm),
            Row(children: [
              Expanded(
                child: InkWell(
                  borderRadius: AppRadius.control,
                  onTap: () => setState(() => _remember = !_remember),
                  child: Row(children: [
                    // Shrunk so the box lines up with the fields' left edge.
                    SizedBox(
                      width: 24,
                      height: 40,
                      child: Checkbox(
                        value: _remember,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) => setState(() => _remember = v ?? true),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    const Flexible(child: Text('Keep me signed in', style: AppText.secondary)),
                  ]),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(padding: const EdgeInsets.only(left: AppSpace.sm), minimumSize: const Size(0, 40), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: () => context.push('/forgot-password'),
                child: const Text('Forgot password?'),
              ),
            ]),
            const SizedBox(height: AppSpace.lg),
            AppButton(label: 'Sign in', expand: true, loading: _busy, onPressed: _submit),
          ]),
        ),
      ),
    );
  }
}
