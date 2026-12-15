import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../shared/components/brand.dart';
import '../data/auth_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Shared frame for the sign-in family of screens.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.child, this.showBack = false, this.footer});
  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: showBack ? const AppTopBar() : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: IntrinsicHeight(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(height: showBack ? AppSpace.sm : AppSpace.xxxl),
                  if (!showBack) ...[
                    const FadeSlideIn(child: Padding(padding: EdgeInsets.symmetric(horizontal: AppSpace.sm), child: Align(alignment: Alignment.centerLeft, child: NexoraWordmark(size: 34, showTagline: true)))),
                    const SizedBox(height: AppSpace.xxl),
                  ],
                  FadeSlideIn(
                    index: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Semantics(header: true, child: Text(title, style: AppText.display)),
                        const SizedBox(height: AppSpace.sm),
                        Text(subtitle, style: AppText.body.copyWith(color: AppColors.textSecondary)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  FadeSlideIn(
                    index: 2,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(borderRadius: AppRadius.card, boxShadow: AppShadows.raised),
                      child: AppCard(elevated: false, padding: const EdgeInsets.fromLTRB(AppSpace.lg + 2, AppSpace.xl, AppSpace.lg + 2, AppSpace.lg + 2), child: child),
                    ),
                  ),
                  const Spacer(),
                  if (footer != null) ...[const SizedBox(height: AppSpace.xl), footer!],
                  const SizedBox(height: AppSpace.xl),
                  const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(AppIcons.shield, size: 13, color: AppColors.textTertiary),
                    SizedBox(width: 6),
                    Text('Encrypted session · stored in your phone\'s keystore', style: AppText.caption),
                  ]),
                  const SizedBox(height: AppSpace.lg),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline banner for a sign-in error or notice.
class AuthNotice extends StatelessWidget {
  const AuthNotice(this.text, {super.key, this.error = true});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final fg = error ? AppColors.danger : AppColors.info;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: error ? AppColors.dangerBg : AppColors.infoBg,
        borderRadius: AppRadius.control,
        border: Border.all(color: error ? AppColors.dangerLine : AppColors.infoLine),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(error ? AppIcons.error : AppIcons.info, color: fg, size: 18),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppText.secondary.copyWith(color: fg))),
      ]),
    );
  }
}

/// Live checklist for the backend's password policy.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist(this.password, {super.key});
  final String password;

  @override
  Widget build(BuildContext context) {
    Widget rule(bool ok, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            Icon(ok ? AppIcons.checkCircle : AppIcons.radioOff, size: 15, color: ok ? AppColors.success : AppColors.textTertiary),
            const SizedBox(width: 6),
            Text(text, style: AppText.caption.copyWith(color: ok ? AppColors.success : AppColors.textTertiary)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      rule(PasswordRules.length(password), 'At least 8 characters'),
      rule(PasswordRules.upper(password) && PasswordRules.lower(password), 'Upper and lower case letters'),
      rule(PasswordRules.digit(password), 'A number'),
      rule(PasswordRules.symbol(password), 'A symbol (e.g. ! @ # \$)'),
    ]);
  }
}
