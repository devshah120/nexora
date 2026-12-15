import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/components/dash_chart_view.dart';
import '../data/dashboard_models.dart';
import '../data/hr_dashboard.dart';
import '../../../core/theme/app_icons.dart';

/// Home's HR section for HRMS workspaces (the web's HR Dashboard).
class HrPulse extends ConsumerWidget {
  const HrPulse({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(hrDashboardProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('People pulse'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: async.when(
          skipLoadingOnRefresh: true,
          loading: () => _TwoColumn(
            children: List.generate(4, (_) => const AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 80, height: 11), SizedBox(height: 12), Skeleton(width: 60, height: 20)]))),
          ),
          error: (e, _) => AppCard(padding: EdgeInsets.zero, child: ErrorState(error: e, compact: true, onRetry: () => ref.invalidate(hrDashboardProvider))),
          data: (d) => _body(d),
        ),
      ),
    ]);
  }

  Widget _body(HrDashboardData d) {
    final pay = d.latestPayroll;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _TwoColumn(
        children: [
          _Tile(icon: AppIcons.people, label: 'Headcount', value: '${d.headcount}', hint: d.maxEmployees == null ? null : 'of ${d.maxEmployees} in plan'),
          _Tile(icon: AppIcons.registered, label: 'Present today', value: '${d.present}', hint: d.halfDay > 0 ? '+${d.halfDay} half day' : null, tone: d.present > 0 ? AppColors.success : null),
          _Tile(icon: AppIcons.leave, label: 'On leave today', value: '${d.onLeave}', tone: d.onLeave > 0 ? AppColors.info : null),
          _Tile(icon: AppIcons.help, label: 'Not marked', value: '${d.unmarked}', tone: d.unmarked > 0 ? AppColors.warning : null),
          _Tile(icon: AppIcons.pending, label: 'Leave requests', value: '${d.pendingLeaveCount}', hint: 'pending', tone: d.pendingLeaveCount > 0 ? AppColors.warning : null),
          _Tile(icon: AppIcons.receipt, label: 'Claims pending', value: '${d.pendingClaimCount}', hint: d.pendingClaimCount > 0 ? Money.compact(d.pendingClaimAmount) : null, tone: d.pendingClaimCount > 0 ? AppColors.warning : null),
          _Tile(icon: AppIcons.calendarEdit, label: 'Corrections', value: '${d.pendingCorrections}', hint: 'pending', tone: d.pendingCorrections > 0 ? AppColors.warning : null),
          _Tile(icon: AppIcons.personAdd, label: 'Joined this month', value: '${d.joiners}', hint: d.exits > 0 ? '${d.exits} left' : null),
        ],
      ),
      if (d.headcount > 0) ...[const SizedBox(height: AppSpace.sm), _AttendanceBar(d: d)],
      if (pay != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const IconTile(AppIcons.payroll, size: 34),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Text('Payroll · ${pay.str('period')}', style: AppText.bodyStrong)),
              StatusBadge(pay.str('status'), dense: true),
            ]),
            const SizedBox(height: AppSpace.md),
            Text(Money.format(pay.money('totalNet')), style: AppText.figure.copyWith(fontSize: 24)),
            Text('Net pay for ${pay.integer('employeeCount')} employees · Gross ${Money.format(pay.money('totalGross'))}', style: AppText.caption),
          ]),
        ),
      ],
      if (d.payrollTrend.length > 1) ...[
        const SizedBox(height: AppSpace.sm),
        DashChartView(
          chart: DashChart(
            key: 'payroll-trend',
            title: 'Payroll trend',
            type: 'groupedBar',
            valueKind: 'money',
            series: [
              // Plot geometry only; the figures above come from the decimal strings.
              ChartSeries('Gross', '#2F80ED', [for (final p in d.payrollTrend) ChartPoint(p.str('period'), double.tryParse(p.money('gross')) ?? 0, null)]),
              ChartSeries('Net', '#0F9F8C', [for (final p in d.payrollTrend) ChartPoint(p.str('period'), double.tryParse(p.money('net')) ?? 0, null)]),
            ],
          ),
        ),
      ],
      if (d.departments.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        DashChartView(
          chart: DashChart(
            key: 'departments',
            title: 'Headcount by department',
            type: 'hbar',
            valueKind: 'count',
            series: [ChartSeries('Employees', '#2F80ED', [for (final x in d.departments.take(8)) ChartPoint(x.str('name', '—'), x.number('count').toDouble(), null)])],
          ),
        ),
      ],
      if (d.pendingLeaves.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        SectionCard(title: 'Leave requests waiting', children: [
          for (final l in d.pendingLeaves.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Avatar(l.str('employeeName', '?'), size: 30),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.str('employeeName'), style: AppText.body),
                    Text('${l.str('leaveType')} · ${_range(l.str('fromDate'), l.str('toDate'))} · ${formatQty(l.number('days'))}d', style: AppText.caption),
                  ]),
                ),
              ]),
            ),
        ]),
      ],
      if (d.onLeaveToday.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        SectionCard(title: 'On leave today', children: [Text(d.onLeaveToday.join(', '), style: AppText.body)]),
      ],
      if (d.celebrations.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        SectionCard(title: 'Celebrations', children: [
          for (final c in d.celebrations)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Icon(c.str('kind') == 'BIRTHDAY' ? AppIcons.cake : AppIcons.award, size: 18, color: AppColors.accent),
                const SizedBox(width: AppSpace.md),
                Expanded(child: Text(c.str('kind') == 'BIRTHDAY' ? '${c.str('name')}’s birthday' : '${c.str('name')} · ${c.integer('years')} year${c.integer('years') == 1 ? '' : 's'}', style: AppText.body)),
                Text(Dates.dayShort(Dates.parseDay(c.str('date'))), style: AppText.caption),
              ]),
            ),
        ]),
      ],
      if (d.holidays.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        SectionCard(title: 'Upcoming holidays', children: [
          for (final h in d.holidays.take(5)) KeyValueRow(h.str('name'), Dates.dayKeyLabel(h.str('date'))),
        ]),
      ],
      if (d.announcements.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        SectionCard(title: 'Announcements', children: [
          for (final a in d.announcements.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.str('title'), style: AppText.bodyStrong),
                Text(a.str('message'), style: AppText.secondary, maxLines: 3, overflow: TextOverflow.ellipsis),
              ]),
            ),
        ]),
      ],
    ]);
  }

  static String _range(String from, String to) =>
      from == to ? Dates.dayShort(Dates.parseDay(from)) : '${Dates.dayShort(Dates.parseDay(from))} – ${Dates.dayShort(Dates.parseDay(to))}';
}

/// Two equal columns whose tiles take their natural height, so large system
/// font sizes grow the tiles instead of clipping them.
class _TwoColumn extends StatelessWidget {
  const _TwoColumn({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - AppSpace.sm) / 2;
      return Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.sm,
        children: [for (final child in children) SizedBox(width: w, child: child)],
      );
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.value, this.hint, this.tone});
  final IconData icon;
  final String label;
  final String value;
  final String? hint;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.md + 2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconTile(icon, size: 30, color: tone ?? AppColors.textSecondary, background: tone == null ? AppColors.neutralBg : tone!.withValues(alpha: 0.1)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(label, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: AppSpace.md),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppText.figure.copyWith(fontSize: 21)))),
            if (hint != null) ...[const SizedBox(width: 6), Flexible(child: Text(hint!, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis))],
          ]),
        ]),
      ),
    );
  }
}

/// Today's attendance as one segmented bar.
class _AttendanceBar extends StatelessWidget {
  const _AttendanceBar({required this.d});
  final HrDashboardData d;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Present', d.present, AppColors.success),
      ('Half day', d.halfDay, AppColors.warning),
      ('On leave', d.onLeave, AppColors.info),
      ('Absent', d.absent, AppColors.danger),
      ('Not marked', d.unmarked, AppColors.borderStrong),
    ].where((p) => p.$2 > 0).toList();
    final total = parts.fold<int>(0, (a, p) => a + p.$2);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Attendance today', style: AppText.bodyStrong)),
          Text('${d.headcount} on the rolls', style: AppText.caption),
        ]),
        const SizedBox(height: AppSpace.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              for (final p in parts) Expanded(flex: p.$2, child: Container(color: p.$3)),
              if (total == 0) Expanded(child: Container(color: AppColors.divider)),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.md, runSpacing: 4, children: [
          for (final p in parts)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 5),
              Text('${p.$1} ${p.$2}', style: AppText.caption),
            ]),
        ]),
      ]),
    );
  }
}
