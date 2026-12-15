import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/theme/app_icons.dart';

/// Labelled date input that opens the platform date picker.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.required = false, this.firstDate, this.lastDate, this.clearable = false, this.errorText, this.helper});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool required;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool clearable;
  final String? errorText;
  final String? helper;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final first = firstDate ?? DateTime(now.year - 5);
    final last = lastDate ?? DateTime(now.year + 5);
    var initial = value ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last, helpText: label);
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(label, required: required),
      InkWell(
        onTap: () => _pick(context),
        borderRadius: AppRadius.control,
        child: InputDecorator(
          decoration: InputDecoration(
            errorText: errorText,
            errorMaxLines: 3,
            helperText: helper,
            helperStyle: AppText.caption,
            helperMaxLines: 3,
            prefixIcon: const Icon(AppIcons.calendar, size: 18),
            suffixIcon: clearable && value != null ? IconButton(tooltip: 'Clear', icon: const Icon(AppIcons.close, size: 18), onPressed: () => onChanged(null)) : null,
          ),
          child: Text(value == null ? 'Select date' : Dates.day(value), style: AppText.body.copyWith(color: value == null ? AppColors.textTertiary : AppColors.textPrimary)),
        ),
      ),
    ]);
  }
}
