import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../ops/op_screens.dart';
import '../../ops/self_ops.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import 'hr_widgets.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Month calendar of the employee's own attendance, coded exactly as the
/// server's `summarizeMonth()` classifies each day (the same source payroll
/// uses for loss-of-pay).
class MyAttendanceScreen extends ConsumerStatefulWidget {
  const MyAttendanceScreen({super.key});

  @override
  ConsumerState<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends ConsumerState<MyAttendanceScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(selfAttendanceProvider((_month.year, _month.month)));
    final isCurrent = _month.year == DateTime.now().year && _month.month == DateTime.now().month;
    return Scaffold(
      appBar: AppTopBar(title: const Text('My attendance'), actions: [
        IconButton(tooltip: 'My correction requests', icon: const Icon(AppIcons.calendarEdit), onPressed: () => context.push('/ops/${myCorrectionsOp.key}')),
      ]),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(selfAttendanceProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          children: [
            if (isCurrent) ...[const PunchCard(), const SizedBox(height: AppSpace.md)],
            AppCard(
              padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.lg),
              child: Column(children: [
                Row(children: [
                  IconButton(tooltip: 'Previous month', icon: const Icon(AppIcons.chevronLeft), onPressed: () => _shift(-1)),
                  Expanded(child: Text(Dates.month(_month), style: AppText.headline, textAlign: TextAlign.center)),
                  IconButton(tooltip: 'Next month', icon: const Icon(AppIcons.chevronRight), onPressed: isCurrent ? null : () => _shift(1)),
                ]),
                const SizedBox(height: AppSpace.sm),
                async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => const Padding(padding: EdgeInsets.symmetric(horizontal: AppSpace.sm), child: Skeleton(height: 260, radius: AppRadius.md)),
                  error: (e, _) => ErrorState(error: e, compact: true, onRetry: () => ref.invalidate(selfAttendanceProvider)),
                  data: (m) => _Calendar(month: _month, days: m.days),
                ),
              ]),
            ),
            const SizedBox(height: AppSpace.md),
            if (async.value != null) _Summary(summary: async.value!.summary),
            const SizedBox(height: AppSpace.md),
            Wrap(spacing: AppSpace.md, runSpacing: AppSpace.sm, children: [
              for (final code in const ['P', 'A', 'HD', 'L', 'LOP', 'H', 'WO', '?'])
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: attendanceCodeStyle(code).$2, border: Border.all(color: attendanceCodeStyle(code).$1), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 5),
                  Text(attendanceCodeStyle(code).$3, style: AppText.caption),
                ]),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.month, required this.days});
  final DateTime month;
  final List<AttendanceDay> days;

  @override
  Widget build(BuildContext context) {
    // Monday-first grid. JS weekday: 0 = Sunday.
    final first = DateTime(month.year, month.month, 1);
    final lead = (first.weekday + 6) % 7;
    final byDay = {for (final d in days) d.day: d};
    final count = DateTime(month.year, month.month + 1, 0).day;
    final cells = <Widget>[
      for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S']) Center(child: Text(w, style: AppText.caption.copyWith(fontWeight: FontWeight.w600))),
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= count; d++) _DayCell(day: d, data: byDay[d]),
    ];
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      children: cells,
    );
  }
}

class _DayCell extends ConsumerWidget {
  const _DayCell({required this.day, required this.data});
  final int day;
  final AttendanceDay? data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (fg, bg, label) = attendanceCodeStyle(data?.code ?? '');
    final today = DateTime.now();
    final isToday = data != null && data!.date == Dates.api(today);
    return Semantics(
      label: '$day ${label.isEmpty ? '' : label}',
      button: data != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: data == null
            ? null
            : () => showAppSheet<void>(
                  context,
                  builder: (sheet) => Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      Text(Dates.dayKeyLabel(data!.date), style: AppText.title),
                      const SizedBox(height: AppSpace.md),
                      KeyValueRow('Status', label.isEmpty ? '—' : label),
                      if (data!.holiday != null) KeyValueRow('Holiday', data!.holiday!),
                      KeyValueRow('Check in', data!.checkIn),
                      KeyValueRow('Check out', data!.checkOut),
                      const SizedBox(height: AppSpace.sm),
                      AppButton.secondary(
                        label: askCorrection.label,
                        expand: true,
                        onPressed: () async {
                          Navigator.pop(sheet);
                          await runOpAction(context, ref, askCorrection, {'date': data!.date, 'checkIn': data!.checkIn, 'checkOut': data!.checkOut});
                        },
                      ),
                    ]),
                  ),
                ),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isToday ? AppColors.primary : (data?.code == '?' ? AppColors.warningLine : Colors.transparent), width: isToday ? 1.5 : 1),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$day', style: AppText.label.copyWith(color: data?.code == '' || data == null ? AppColors.textTertiary : AppColors.textPrimary, fontWeight: isToday ? FontWeight.w700 : FontWeight.w500)),
            if ((data?.code ?? '').isNotEmpty && data!.code != '-') Text(data!.code, style: AppText.caption.copyWith(fontSize: 9.5, height: 1.1, fontWeight: FontWeight.w700, color: fg)),
          ]),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary});
  final Json summary;

  @override
  Widget build(BuildContext context) {
    const order = [
      ('present', 'Present'),
      ('absent', 'Absent'),
      ('halfDays', 'Half days'),
      ('paidLeave', 'Paid leave'),
      ('unpaidLeave', 'Unpaid leave'),
      ('holidays', 'Holidays'),
      ('weeklyOffs', 'Weekly offs'),
      ('onDuty', 'On duty'),
      ('lateDays', 'Late days'),
      ('unmarked', 'Not marked'),
      ('lopDays', 'Loss-of-pay days'),
    ];
    return SectionCard(title: 'This month', children: [
      for (final (k, label) in order)
        if (summary[k] != null) KeyValueRow(label, formatQty(summary.number(k)), emphasize: k == 'lopDays' && summary.number(k) > 0),
      if (summary.number('unmarked') > 0) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Days not marked are paid as present unless HR marks them.', style: AppText.caption)),
    ]);
  }
}
