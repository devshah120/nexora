import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/app_icons.dart';

/// The "New …" button floating over a list.
class NewButton extends StatelessWidget {
  const NewButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  /// Room to leave under a list so its last row clears the button.
  static const listPadding = EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96);

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        heroTag: null,
        onPressed: onPressed,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(AppIcons.add),
        label: Text(label),
      );
}
