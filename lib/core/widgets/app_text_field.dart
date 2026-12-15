import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../theme/app_icons.dart';

/// Labelled form field: the label sits above the input (never a floating
/// label), required fields carry a red asterisk, and the server's field error
/// can be passed in through [errorText].
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.required = false,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.suffix,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.autofillHints,
    this.inputFormatters,
    this.helper,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hint;
  final bool required;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? prefixIcon;
  final Widget? suffix;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final String? helper;
  final bool autofocus;
  final TextCapitalization textCapitalization;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) FieldLabel(widget.label!, required: widget.required),
        TextFormField(
          controller: widget.controller,
          obscureText: _hidden,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          validator: widget.validator,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onSubmitted,
          maxLines: widget.obscure ? 1 : widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          onTap: widget.onTap,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          autofocus: widget.autofocus,
          textCapitalization: widget.textCapitalization,
          style: AppText.body,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            hintText: widget.hint,
            errorText: widget.errorText,
            errorMaxLines: 3,
            helperText: widget.helper,
            helperStyle: AppText.caption,
            helperMaxLines: 2,
            counterText: '',
            prefixIcon: widget.prefixIcon == null ? null : Icon(widget.prefixIcon, size: 20),
            suffixIcon: widget.obscure
                ? IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    icon: Icon(_hidden ? AppIcons.eye : AppIcons.eyeOff, size: 20),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : widget.suffix,
          ),
        ),
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.required = false});
  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(text: text, children: [
          if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.danger)),
        ]),
        style: AppText.label.copyWith(color: AppColors.textPrimary),
      ),
    );
  }
}

/// Search input with a 350 ms debounce so typing doesn't hammer the API.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.onChanged, this.hint = 'Search', this.initial = '', this.autofocus = false, this.trailing});
  final ValueChanged<String> onChanged;
  final String hint;
  final String initial;
  final bool autofocus;
  final Widget? trailing;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _c = TextEditingController(text: widget.initial);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      autofocus: widget.autofocus,
      onChanged: _changed,
      textInputAction: TextInputAction.search,
      style: AppText.body,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
        prefixIcon: const Icon(AppIcons.search, size: 18),
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 46),
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        // Sits on the canvas as a soft well; turns white with the indigo
        // ring when focused.
        fillColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.focused) ? AppColors.surface : AppColors.surfaceSunken.withValues(alpha: 0.7)),
        enabledBorder: const OutlineInputBorder(borderRadius: AppRadius.control, borderSide: BorderSide(color: Colors.transparent)),
        suffixIcon: _c.text.isEmpty
            ? widget.trailing
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(AppIcons.close, size: 18),
                onPressed: () {
                  _c.clear();
                  _changed('');
                },
              ),
      ),
    );
  }
}
