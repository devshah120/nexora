import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The top bar of every pushed screen: the theme's [AppBar] with its back
/// button and actions drawn as round white buttons.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({super.key, this.title, this.actions});
  final Widget? title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  static final _round = IconButtonThemeData(
    style: IconButton.styleFrom(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      iconSize: AppIconSize.md,
      fixedSize: const Size(40, 40),
      minimumSize: const Size(40, 40),
      padding: EdgeInsets.zero,
      shape: const CircleBorder(side: BorderSide(color: AppColors.cardLine)),
      tapTargetSize: MaterialTapTargetSize.padded,
    ).copyWith(overlayColor: WidgetStatePropertyAll(AppColors.primary.withValues(alpha: 0.08))),
  );

  @override
  Widget build(BuildContext context) {
    return IconButtonTheme(
      data: _round,
      child: AppBar(
        toolbarHeight: 60,
        leadingWidth: 60,
        title: title,
        actions: actions,
        actionsPadding: const EdgeInsets.only(right: AppSpace.sm),
      ),
    );
  }
}

/// A floating white panel for a screen's bottom actions (save, approve,
/// cancel…), kept clear of the gesture bar.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md + MediaQuery.paddingOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.cardLine),
          boxShadow: AppShadows.raised,
        ),
        child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: child),
      ),
    );
  }
}
