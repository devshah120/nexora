import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'motion.dart';

enum AppButtonVariant { primary, secondary, ghost, danger }

/// The one button. 48dp tall (Android's touch target), 38dp when [compact].
/// Shows a spinner while [loading] and ignores taps meanwhile, so a slow
/// network can never submit twice. Dips slightly while pressed.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.compact = false,
  });

  const AppButton.secondary({super.key, required this.label, required this.onPressed, this.icon, this.loading = false, this.expand = false, this.compact = false})
      : variant = AppButtonVariant.secondary;

  const AppButton.ghost({super.key, required this.label, required this.onPressed, this.icon, this.loading = false, this.expand = false, this.compact = false})
      : variant = AppButtonVariant.ghost;

  const AppButton.danger({super.key, required this.label, required this.onPressed, this.icon, this.loading = false, this.expand = false, this.compact = false})
      : variant = AppButtonVariant.danger;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final onTap = loading ? null : onPressed;
    final disabled = onTap == null && !loading;
    final fg = switch (variant) {
      AppButtonVariant.primary || AppButtonVariant.danger => AppColors.textOnPrimary,
      AppButtonVariant.secondary => AppColors.textPrimary,
      AppButtonVariant.ghost => AppColors.primary,
    };
    final height = compact ? 38.0 : 48.0;
    final child = AnimatedSwitcher(
      duration: AppMotion.fast,
      child: loading
          ? SizedBox(key: const ValueKey('l'), width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
          : Row(
              key: const ValueKey('c'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: compact ? AppIconSize.sm : 18), SizedBox(width: compact ? 6 : AppSpace.sm)],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: (compact ? AppText.label : AppText.bodyStrong).copyWith(color: disabled ? null : fg, fontWeight: FontWeight.w600, letterSpacing: -0.1),
                  ),
                ),
              ],
            ),
    );
    final size = Size(expand ? double.infinity : 64, height);
    final padding = EdgeInsets.symmetric(horizontal: compact ? 12 : 20);

    final Widget button = switch (variant) {
      AppButtonVariant.primary => FilledButton(onPressed: onTap, style: FilledButton.styleFrom(minimumSize: size, padding: padding), child: child),
      AppButtonVariant.danger => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(minimumSize: size, padding: padding, backgroundColor: AppColors.danger, disabledBackgroundColor: AppColors.dangerBg, disabledForegroundColor: AppColors.danger.withValues(alpha: 0.5)),
          child: child,
        ),
      AppButtonVariant.secondary => OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(minimumSize: size, padding: padding), child: child),
      AppButtonVariant.ghost => TextButton(onPressed: onTap, style: TextButton.styleFrom(minimumSize: size, padding: padding), child: child),
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: loading ? '$label, working' : label,
      excludeSemantics: true,
      child: Pressable(enabled: onTap != null, scale: 0.97, child: button),
    );
  }
}
