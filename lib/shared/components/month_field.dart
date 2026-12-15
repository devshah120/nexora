import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/feedback.dart';
import 'record_picker.dart';
import '../../core/theme/app_icons.dart';

String monthKey(int year, int month) => '$year-${month.toString().padLeft(2, '0')}';

(int, int)? parseMonth(String key) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(key);
  return m == null ? null : (int.parse(m[1]!), int.parse(m[2]!));
}

/// Chooses a month; returns "yyyy-MM".
Future<String?> pickMonth(BuildContext context, {String title = 'Month', String current = ''}) {
  final now = DateTime.now();
  var year = parseMonth(current)?.$1 ?? now.year;
  return showAppSheet<String>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: AppText.title),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Previous year', icon: const Icon(AppIcons.chevronLeft), onPressed: () => setState(() => year--)),
            SizedBox(width: 72, child: Text('$year', textAlign: TextAlign.center, style: AppText.headline)),
            IconButton(tooltip: 'Next year', icon: const Icon(AppIcons.chevronRight), onPressed: () => setState(() => year++)),
          ]),
          const SizedBox(height: AppSpace.sm),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpace.sm,
            crossAxisSpacing: AppSpace.sm,
            childAspectRatio: 2.4,
            children: [
              for (var m = 1; m <= 12; m++)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: monthKey(year, m) == current ? AppColors.primarySoft : null,
                    side: BorderSide(color: monthKey(year, m) == current ? AppColors.primaryBorder : AppColors.border),
                  ),
                  onPressed: () => Navigator.pop(ctx, monthKey(year, m)),
                  child: Text(Dates.month(DateTime(year, m)).substring(0, 3), style: AppText.body),
                ),
            ],
          ),
        ]),
      ),
    ),
  );
}

class MonthField extends StatelessWidget {
  const MonthField({super.key, required this.label, required this.value, required this.onChanged, this.required = false, this.helper, this.errorText});
  final String label;

  /// "yyyy-MM"
  final String value;
  final bool required;
  final String? helper;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final ym = parseMonth(value);
    return RecordPickerField(
      label: label,
      required: required,
      helper: helper,
      errorText: errorText,
      icon: AppIcons.calendarGrid,
      placeholder: 'Choose a month',
      value: ym == null ? null : Dates.month(DateTime(ym.$1, ym.$2)),
      onTap: () async {
        final v = await pickMonth(context, title: label, current: value);
        if (v != null) onChanged(v);
      },
    );
  }
}

/// ‹ March 2026 › above a screen that works a month at a time.
class MonthBar extends StatelessWidget {
  const MonthBar({super.key, required this.year, required this.month, required this.onChanged});
  final int year;
  final int month;
  final void Function(int year, int month) onChanged;

  void _move(int by) {
    final d = DateTime(year, month + by);
    onChanged(d.year, d.month);
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton(tooltip: 'Previous month', icon: const Icon(AppIcons.chevronLeft), onPressed: () => _move(-1)),
        Expanded(
          child: TextButton(
            onPressed: () async {
              final v = await pickMonth(context, current: monthKey(year, month));
              final ym = v == null ? null : parseMonth(v);
              if (ym != null) onChanged(ym.$1, ym.$2);
            },
            child: Text(Dates.month(DateTime(year, month)), style: AppText.headline),
          ),
        ),
        IconButton(tooltip: 'Next month', icon: const Icon(AppIcons.chevronRight), onPressed: () => _move(1)),
      ]);
}
