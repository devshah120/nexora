import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import 'hr_widgets.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Employee self-service overview (`/hr/me` on the web).
class MyWorkspaceScreen extends ConsumerWidget {
  const MyWorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final access = me?.access;
    final async = ref.watch(selfProfileProvider);

    final links = [
      if (access?.can(SelfPerms.attendance) ?? false) (AppIcons.calendarMonth, 'Attendance', '/hr/me/attendance'),
      if (access?.can(SelfPerms.leave) ?? false) (AppIcons.leave, 'Leave', '/hr/me/leave'),
      if (access?.can(SelfPerms.payslips) ?? false) (AppIcons.payslip, 'Payslips', '/hr/me/payslips'),
      if (access?.can(SelfPerms.claims) ?? false) (AppIcons.receipt, 'Claims', '/hr/me/claims'),
      if (access?.can(SelfPerms.advances) ?? false) (AppIcons.savings, 'Advances', '/hr/me/advances'),
      if (access?.can(SelfPerms.geofence) ?? false) (AppIcons.mapPin, 'Work location', '/hr/me/geofence'),
      if ((access?.can(SelfPerms.team) ?? false) && (me?.directReports ?? 0) > 0) (AppIcons.team, 'Team', '/hr/me/team'),
    ];

    return Scaffold(
      appBar: const AppTopBar(title: Text('My workspace')),
      body: AsyncView<SelfProfile>(
        value: async,
        onRetry: () => ref.invalidate(selfProfileProvider),
        builder: (p) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(selfProfileProvider);
            ref.invalidate(selfAttendanceProvider);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xxl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, 0),
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Row(children: [
                    Avatar(p.employee.name, size: 52, ring: true),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.employee.name, style: AppText.headline),
                        Text([p.employee.designation, p.employee.department].where((s) => s.isNotEmpty).join(' · '), style: AppText.secondary),
                        Text([p.employee.code, if (p.employee.manager.isNotEmpty) 'Reports to ${p.employee.manager}'].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                      ]),
                    ),
                  ]),
                ),
              ),
              if (access?.canAny([SelfPerms.overview, SelfPerms.attendance]) ?? false) const Padding(padding: EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.md, AppSpace.gutter, 0), child: PunchCard()),
              if (links.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.md, AppSpace.gutter, 0),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: AppSpace.sm,
                    crossAxisSpacing: AppSpace.sm,
                    childAspectRatio: 1.15,
                    children: [
                      for (final (icon, label, route) in links)
                        Semantics(
                          button: true,
                          label: label,
                          excludeSemantics: true,
                          child: AppCard(
                            onTap: () => context.push(route),
                            padding: const EdgeInsets.all(AppSpace.sm),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              IconTile(icon, size: 40),
                              const SizedBox(height: AppSpace.sm),
                              Text(label, style: AppText.label.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              const SectionHeader('Leave balance'),
              LeaveBalanceStrip(balances: p.leaveBalances, onTap: (access?.can(SelfPerms.leave) ?? false) ? (_) => context.push('/hr/me/leave') : null),
              if (p.announcements.isNotEmpty) ...[
                const SectionHeader('Announcements'),
                for (final a in p.announcements)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.sm),
                    child: AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          if (a.pinned) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(AppIcons.pin, size: 14, color: AppColors.primary, semanticLabel: 'Pinned')),
                          Expanded(child: Text(a.title, style: AppText.bodyStrong)),
                          Text(Dates.dayKeyLabel(a.publishDate), style: AppText.caption),
                        ]),
                        const SizedBox(height: 4),
                        Text(a.message, style: AppText.secondary),
                      ]),
                    ),
                  ),
              ],
              if (p.holidays.isNotEmpty) ...[
                const SectionHeader('Upcoming holidays'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < p.holidays.length; i++) ...[
                        if (i > 0) const Divider(indent: AppSpace.lg),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                          child: Row(children: [
                            const IconTile(AppIcons.holiday, size: 32, color: AppColors.accent, background: AppColors.accentSoft),
                            const SizedBox(width: AppSpace.md),
                            Expanded(child: Text(p.holidays[i].name, style: AppText.body)),
                            Text(Dates.dayKeyLabel(p.holidays[i].date), style: AppText.caption),
                          ]),
                        ),
                      ],
                    ]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
