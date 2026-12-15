import 'package:flutter/material.dart';

import '../network/api_exception.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';
import 'app_text_field.dart';
import 'motion.dart';
import 'status_badge.dart';
import '../theme/app_icons.dart';

/// Toasts (snackbars) in three tones. Errors show the server's message.
abstract final class Toast {
  static void show(BuildContext context, String message, {Tone tone = Tone.neutral}) {
    final icon = switch (tone) {
      Tone.success => AppIcons.checkCircle,
      Tone.danger => AppIcons.error,
      Tone.warning => AppIcons.clock,
      _ => AppIcons.info,
    };
    // Tone colours lightened for the navy toast (AA on navy).
    final color = switch (tone) {
      Tone.success => const Color(0xFF6CE9A6),
      Tone.danger => const Color(0xFFFDA29B),
      Tone.warning => const Color(0xFFFEC84B),
      _ => AppColors.primaryBorder,
    };
    if (tone == Tone.success) Haptics.success();
    if (tone == Tone.danger) Haptics.warning();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.lg, AppSpace.md + 2),
        content: Semantics(
          liveRegion: true,
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: AppIconSize.sm),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text(message, style: AppText.body.copyWith(color: AppColors.onNavy, fontWeight: FontWeight.w500))),
          ]),
        ),
        duration: Duration(milliseconds: tone == Tone.danger ? 4500 : 3000),
      ));
  }

  static void success(BuildContext context, String message) => show(context, message, tone: Tone.success);
  static void error(BuildContext context, Object error) =>
      show(context, error is ApiException ? error.displayMessage : 'Something went wrong. Try again.', tone: Tone.danger);

  /// A change was stored for maker–checker approval instead of applied.
  static void held(BuildContext context, String? message) =>
      show(context, message ?? 'Sent for approval. It will apply once approved.', tone: Tone.warning);
}

/// Modal bottom sheet with the app's chrome.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scrollable = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: AppMotion.reduced(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(duration: AppMotion.slow, reverseDuration: AppMotion.base, curve: AppMotion.emphasized, reverseCurve: AppMotion.exit),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: scrollable ? SingleChildScrollView(child: builder(ctx)) : builder(ctx),
    ),
  );
}

/// Confirmation sheet. Returns true when confirmed.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (destructive) ...[
          const Align(alignment: Alignment.centerLeft, child: _SheetIcon(AppIcons.warning, color: AppColors.danger, background: AppColors.dangerBg)),
          const SizedBox(height: AppSpace.md),
        ],
        Text(title, style: AppText.title),
        if (message != null) ...[const SizedBox(height: AppSpace.sm), Text(message, style: AppText.secondary)],
        const SizedBox(height: AppSpace.xl),
        destructive
            ? AppButton.danger(label: confirmLabel, expand: true, onPressed: () => Navigator.pop(ctx, true))
            : AppButton(label: confirmLabel, expand: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: AppSpace.sm),
        AppButton.ghost(label: 'Cancel', expand: true, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    ),
  );
  return ok ?? false;
}

/// Sheet that asks for a note and runs [onSubmit] with it, showing the
/// server's error inline if the action is refused. Returns true on success.
Future<bool> noteActionSheet(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required Future<void> Function(String note) onSubmit,
  String? message,
  String fieldLabel = 'Note',
  String? hint,
  int minLength = 0,
  bool destructive = false,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    builder: (ctx) => _NoteSheet(
      title: title,
      message: message,
      actionLabel: actionLabel,
      fieldLabel: fieldLabel,
      hint: hint,
      minLength: minLength,
      destructive: destructive,
      onSubmit: onSubmit,
    ),
  );
  return ok ?? false;
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.title, required this.actionLabel, required this.fieldLabel, required this.minLength, required this.destructive, required this.onSubmit, this.message, this.hint});
  final String title;
  final String? message;
  final String actionLabel;
  final String fieldLabel;
  final String? hint;
  final int minLength;
  final bool destructive;
  final Future<void> Function(String note) onSubmit;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _c = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final note = _c.text.trim();
    if (note.length < widget.minLength) {
      setState(() => _error = widget.minLength <= 1 ? 'This is required' : 'Write at least ${widget.minLength} characters');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(note);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.displayMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.title, style: AppText.title),
        if (widget.message != null) ...[const SizedBox(height: AppSpace.sm), Text(widget.message!, style: AppText.secondary)],
        const SizedBox(height: AppSpace.lg),
        AppTextField(
          label: widget.fieldLabel,
          required: widget.minLength > 0,
          controller: _c,
          hint: widget.hint,
          maxLines: 4,
          minLines: 3,
          maxLength: 500,
          autofocus: true,
          errorText: _error,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: AppSpace.lg),
        widget.destructive
            ? AppButton.danger(label: widget.actionLabel, expand: true, loading: _busy, onPressed: _submit)
            : AppButton(label: widget.actionLabel, expand: true, loading: _busy, onPressed: _submit),
      ]),
    );
  }
}

/// Horizontal single-select chip row (status filters, scopes, periods).
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.selected, required this.onSelected, required this.labelOf, this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.gutter)});
  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T) labelOf;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    // 44dp tall row for the touch target; the pills themselves are 34dp.
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final o = options[i];
          return Center(child: _Pill(label: labelOf(o), selected: o == selected, onTap: () => onSelected(o)));
        },
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.of(context, AppMotion.base);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.96,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!selected) Haptics.select();
            onTap();
          },
          child: Padding(
            // Extends the hit area to 44dp without growing the pill.
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: AnimatedContainer(
              duration: duration,
              curve: AppMotion.curve,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.navy : AppColors.surface,
                borderRadius: AppRadius.chip,
                border: Border.all(color: selected ? AppColors.navy : AppColors.cardLine),
                boxShadow: selected ? const [BoxShadow(color: Color(0x1F0E1726), blurRadius: 8, offset: Offset(0, 2))] : AppShadows.card,
              ),
              child: AnimatedDefaultTextStyle(
                duration: duration,
                style: AppText.label.copyWith(color: selected ? AppColors.onNavy : AppColors.textSecondary, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
                child: Text(label, maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon disc at the top of a sheet (warnings, confirmations).
class _SheetIcon extends StatelessWidget {
  const _SheetIcon(this.icon, {required this.color, required this.background});
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: AppIconSize.md),
    );
  }
}
