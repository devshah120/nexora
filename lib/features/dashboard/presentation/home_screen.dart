import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/me.dart';
import '../../../core/auth/session.dart';
import '../../../core/permissions/access.dart';
import '../../../core/routing/links.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../../../shared/components/dash_chart_view.dart';
import '../../../shared/components/kpi_tile.dart';
import '../../approvals/data/approval_repository.dart';
import '../../documents/data/document_models.dart';
import '../../documents/data/document_repository.dart';
import '../../hr/data/hr_repository.dart';
import '../../hr/presentation/hr_widgets.dart';
import '../../notifications/notification_repository.dart';
import '../../payroll/payroll_repository.dart';
import '../data/dashboard_models.dart';
import '../data/dashboard_repository.dart';
import '../data/hr_dashboard.dart';
import 'hr_pulse.dart';

final _periodProvider = NotifierProvider<_PeriodController, DashPeriod>(_PeriodController.new);

class _PeriodController extends Notifier<DashPeriod> {
  @override
  DashPeriod build() => DashPeriod.month;
  void set(DashPeriod p) => state = p;
}

final _recentInvoicesProvider = FutureProvider.autoDispose<List<DocumentRecord>>((ref) async {
  final page = await ref.watch(documentRepositoryProvider).list(DocTypes.salesInvoices, pageSize: 5);
  return page.items;
});

/// The five newest in-app notices: the activity feed on Home.
final _activityProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final feed = await ref.watch(notificationRepositoryProvider).feed(limit: 5);
  return feed.items;
});

/// Home: who and when, what needs you, the business at a glance, trends,
/// and what just happened. Every figure is the server's; nothing here is
/// computed or invented on the phone.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(approvalCountsProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(_recentInvoicesProvider);
    ref.invalidate(_activityProvider);
    ref.invalidate(selfAttendanceProvider);
    ref.invalidate(hrDashboardProvider);
    ref.invalidate(unreadNotificationsProvider);
    await ref.read(sessionProvider.notifier).reload();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const Scaffold(body: SkeletonList());
    final access = me.access;
    final showPulse = access.hasErp && access.can('analytics.view');
    final showMyDay = me.isEmployee && access.canAny([SelfPerms.overview, SelfPerms.attendance]);
    final showRecent = access.can(DocTypes.salesInvoices.viewPermission);
    // HRMS workspaces: the web's HR Dashboard figures (same permission).
    final showHrPulse = access.hasHrms && access.can('hr-dashboard.view');

    var i = 0;
    Widget enter(Widget w) => FadeSlideIn(index: i++, child: w);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          color: AppColors.primary,
          backgroundColor: AppColors.surface,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xxxl),
            children: [
              enter(_Header(me: me)),
              enter(const Padding(padding: EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, 0), child: _ApprovalsCard())),
              if (showMyDay) enter(const Padding(padding: EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.md, AppSpace.gutter, 0), child: PunchCard(linkToWorkspace: true))),
              if (showPulse) enter(const _BusinessPulse()),
              enter(_QuickActions(access: access, isEmployee: me.isEmployee)),
              if (showHrPulse) enter(const HrPulse()),
              if (showRecent) enter(const _RecentInvoices()),
              enter(const _Activity()),
              if (!showPulse && !showMyDay && !showRecent && !showHrPulse)
                const EmptyState(icon: AppIcons.dashboard, title: 'Your home is ready', message: 'Ask your administrator for access to the modules you work with.'),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.me});
  final Me me;

  @override
  Widget build(BuildContext context) {
    final fy = me.financialYear;
    final today = DateFormat('EEEE, d MMMM').format(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(today.toUpperCase(), style: AppText.overline)),
          const _NotificationBell(),
          const SizedBox(width: AppSpace.sm),
          Semantics(
            button: true,
            label: 'Profile',
            excludeSemantics: true,
            child: InkWell(customBorder: const CircleBorder(), onTap: () => context.go('/profile'), child: Avatar(me.name, size: 40)),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Text('${Dates.greeting()}, ${me.firstName}', style: AppText.pageTitle),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (me.business != null) _Chip(icon: AppIcons.building, label: me.business!.name),
          if (fy != null) _Chip(icon: AppIcons.calendar, label: 'FY ${fy.label}'),
          if (me.roleName.isNotEmpty) _Chip(icon: AppIcons.shield, label: me.roleName),
        ]),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.chip, border: Border.all(color: AppColors.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: AppColors.textTertiary),
        const SizedBox(width: 5),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(label, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ]),
    );
  }
}

/// The bell carries the unread count; notices open in their own screen.
class _NotificationBell extends ConsumerWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    return Semantics(
      label: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            await context.push('/notifications');
            ref.invalidate(unreadNotificationsProvider);
            ref.invalidate(_activityProvider);
          },
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Badge(
                isLabelVisible: unread > 0,
                smallSize: 8,
                label: null,
                backgroundColor: AppColors.danger,
                child: const Icon(AppIcons.bell, size: AppIconSize.md, color: AppColors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Approvals ─────────────────────────────────────────────────────────────

class _ApprovalsCard extends ConsumerWidget {
  const _ApprovalsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(approvalCountsProvider).value;
    if (counts == null || (counts.mine == 0 && counts.sentBack == 0)) return const SizedBox.shrink();
    final mine = counts.mine > 0;
    final title = mine ? '${counts.mine} waiting for your approval' : '${counts.sentBack} sent back to you';
    final detail = mine && counts.sentBack > 0 ? '${counts.sentBack} of yours sent back for changes' : (mine ? 'Review and decide in one place' : 'Update and resubmit, or withdraw');
    return AppCard(
      onTap: () => context.go(mine ? '/approvals' : '/approvals?scope=raised'),
      padding: const EdgeInsets.all(AppSpace.md + 2),
      child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          IconTile(AppIcons.approvals, size: 44, color: mine ? AppColors.primary : AppColors.warning, background: mine ? AppColors.primarySoft : AppColors.warningBg),
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: mine ? AppColors.primary : AppColors.warning, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 2)),
            ),
          ),
        ]),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.bodyStrong),
            const SizedBox(height: 1),
            Text(detail, style: AppText.caption.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: const BoxDecoration(color: AppColors.navy, borderRadius: AppRadius.chip),
          child: Text(mine ? 'Review' : 'Open', style: AppText.label.copyWith(color: AppColors.onNavy, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

// ── Business pulse ────────────────────────────────────────────────────────

class _BusinessPulse extends ConsumerWidget {
  const _BusinessPulse();

  void _open(BuildContext context, String? href) {
    final route = appRouteForWebHref(href);
    if (route != null) context.push(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(_periodProvider);
    final async = ref.watch(dashboardProvider(period));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader('Business overview', subtitle: async.value?.periodLabel),
      ChoiceChips<DashPeriod>(options: DashPeriod.values, selected: period, labelOf: (p) => p.label, onSelected: ref.read(_periodProvider.notifier).set),
      const SizedBox(height: AppSpace.md),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: async.when(
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: true,
          loading: () => const _PulseSkeleton(),
          error: (e, _) => AppCard(padding: EdgeInsets.zero, child: ErrorState(error: e, compact: true, onRetry: () => ref.invalidate(dashboardProvider(period)))),
          data: (d) => AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.base),
            child: KeyedSubtree(key: ValueKey(period), child: _pulse(context, d)),
          ),
        ),
      ),
    ]);
  }

  Widget _pulse(BuildContext context, DashboardData d) {
    Widget? tile(String key, IconData icon) {
      final k = d[key];
      if (k == null) return null;
      return KpiTile(kpi: k, icon: icon, onTap: k.href == null ? null : () => _open(context, k.href));
    }

    final money = [
      tile('receivable', AppIcons.receivable),
      tile('payable', AppIcons.payable),
      tile('totalPurchase', AppIcons.cart),
      tile('unpaidInvoices', AppIcons.invoice),
    ].nonNulls.toList();
    final ops = [
      tile('stockValue', AppIcons.package),
      tile('lowStock', AppIcons.warning),
      tile('pendingSo', AppIcons.pending),
    ].nonNulls.toList();

    final chartKeys = ['sales-vs-purchase', 'revenue-trend', 'receivables-aging', 'collection', 'top-customers', 'top-products'];
    final charts = [for (final key in chartKeys) ...d.charts.where((c) => c.key == key)];
    final otherCharts = d.charts.where((c) => !chartKeys.contains(c.key) && c.key != 'invoice-status' && c.key != 'pending-orders');
    final trend = d.charts.where((c) => c.key == 'revenue-trend' && !c.isEmpty && c.series.isNotEmpty && c.series.first.points.length > 1).firstOrNull;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d['totalSales'] != null) _HeroCard(sales: d['totalSales']!, received: d['received'], paidOut: d['paidOut'], periodLabel: d.periodLabel, trend: trend, onTap: () => _open(context, d['totalSales']!.href)),
      if (money.isNotEmpty) ...[const _GroupLabel('Receivables & payables'), _TileGrid(tiles: money)],
      if (ops.isNotEmpty) ...[const _GroupLabel('Operations'), _TileGrid(tiles: ops)],
      if (d.insights.isNotEmpty) ...[
        const _GroupLabel('Needs attention'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < d.insights.take(3).length; i++) ...[
              if (i > 0) const Divider(indent: AppSpace.lg + 20),
              _InsightRow(insight: d.insights[i], onAction: () => _open(context, d.insights[i].actionHref)),
            ],
          ]),
        ),
      ],
      if (charts.isNotEmpty || otherCharts.isNotEmpty) const _GroupLabel('Trends'),
      for (final c in [...charts, ...otherCharts]) ...[
        DashChartView(chart: c, onPointTap: (p) => _open(context, p.href)),
        const SizedBox(height: AppSpace.sm),
      ],
      if (d.caveats.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        for (final c in d.caveats)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 1), child: Icon(AppIcons.info, size: 13, color: AppColors.textTertiary)),
              const SizedBox(width: 6),
              Expanded(child: Text(c, style: AppText.caption)),
            ]),
          ),
      ],
      if (d.generatedAt != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: Row(children: [
            const Icon(AppIcons.refresh, size: 12, color: AppColors.textTertiary),
            const SizedBox(width: 5),
            Text('Updated ${Dates.relative(d.generatedAt)} · pull down to refresh', style: AppText.caption),
          ]),
        ),
    ]);
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xl, bottom: AppSpace.sm + 2),
        child: Text(text.toUpperCase(), style: AppText.overline),
      );
}

/// Two tiles per row at a fixed height; an odd last tile spans the row.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    // Taller rows when the user's font is large.
    final h = 104 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return Column(children: [
      for (var i = 0; i < tiles.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm),
        SizedBox(
          height: h,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: tiles[i]),
            if (i + 1 < tiles.length) ...[const SizedBox(width: AppSpace.sm), Expanded(child: tiles[i + 1])],
          ]),
        ),
      ],
    ]);
  }
}

/// The headline figure for the period, on navy: total sales, with money
/// collected and paid out beneath, and the revenue trend when the server
/// sent one.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.sales, required this.periodLabel, required this.onTap, this.received, this.paidOut, this.trend});
  final Kpi sales;
  final Kpi? received;
  final Kpi? paidOut;
  final String periodLabel;
  final DashChart? trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget stat(Kpi k, IconData icon) => Expanded(
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: AppColors.navyLine, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: AppIconSize.xs, color: AppColors.onNavy),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.label, style: AppText.caption.copyWith(color: AppColors.onNavyMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(formatKpiValue(k, compact: true), style: AppText.figureSmall.copyWith(color: AppColors.onNavy))),
              ]),
            ),
          ]),
        );

    return Semantics(
      button: sales.href != null,
      label: '${sales.label}, $periodLabel: ${formatKpiValue(sales)}',
      child: Pressable(
        enabled: sales.href != null,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: AppRadius.card,
            boxShadow: AppShadows.hero,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.navyRaised, AppColors.navy]),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: AppRadius.card,
              onTap: sales.href == null ? null : onTap,
              splashColor: Colors.white.withValues(alpha: 0.06),
              highlightColor: Colors.white.withValues(alpha: 0.03),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg + 2, AppSpace.lg + 2, AppSpace.lg + 2, AppSpace.lg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(sales.label, style: AppText.label.copyWith(color: AppColors.onNavyMuted)),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: const BoxDecoration(color: AppColors.navyLine, borderRadius: AppRadius.chip),
                      child: Text(periodLabel, style: AppText.caption.copyWith(color: AppColors.onNavy, fontSize: 11, fontWeight: FontWeight.w500)),
                    ),
                    const Spacer(),
                    if (sales.href != null) const Icon(AppIcons.arrowUpRight, size: AppIconSize.sm, color: AppColors.onNavyMuted),
                  ]),
                  const SizedBox(height: AppSpace.sm),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(formatKpiValue(sales), style: AppText.hero.copyWith(color: AppColors.onNavy, fontSize: 34)),
                  ),
                  if (sales.hint != null) ...[const SizedBox(height: 2), Text(sales.hint!, style: AppText.caption.copyWith(color: AppColors.onNavyMuted))],
                  if (trend != null) ...[const SizedBox(height: AppSpace.md), SizedBox(height: 56, child: _Sparkline(chart: trend!))],
                  if (received != null || paidOut != null) ...[
                    const SizedBox(height: AppSpace.md),
                    const Divider(color: AppColors.navyLine),
                    const SizedBox(height: AppSpace.md),
                    Row(children: [
                      if (received != null) stat(received!, AppIcons.moneyIn),
                      if (received != null && paidOut != null) const SizedBox(width: AppSpace.md),
                      if (paidOut != null) stat(paidOut!, AppIcons.moneyOut),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Axis-free line of the first series, for the hero card.
class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.chart});
  final DashChart chart;

  @override
  Widget build(BuildContext context) {
    final pts = chart.series.first.points;
    var max = 0.0;
    for (final p in pts) {
      if (p.value > max) max = p.value;
    }
    return ExcludeSemantics(
      child: LineChart(
        duration: AppMotion.of(context, AppMotion.chart),
        curve: AppMotion.emphasized,
        LineChartData(
          minY: 0,
          maxY: max <= 0 ? 1 : max * 1.1,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < pts.length; i++) FlSpot(i.toDouble(), pts[i].value)],
              isCurved: true,
              curveSmoothness: 0.3,
              preventCurveOverShooting: true,
              color: AppColors.primaryBorder,
              barWidth: 2,
              dotData: FlDotData(show: true, checkToShowDot: (s, _) => s.x == pts.length - 1, getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 3, color: Colors.white, strokeWidth: 0)),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.primary.withValues(alpha: 0.35), AppColors.primary.withValues(alpha: 0)]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseSkeleton extends StatelessWidget {
  const _PulseSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => const AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 80, height: 11), SizedBox(height: 22), Skeleton(width: 110, height: 20)]));
    return Column(children: [
      Container(
        height: 168,
        decoration: const BoxDecoration(color: AppColors.navy, borderRadius: AppRadius.card),
        padding: const EdgeInsets.all(AppSpace.lg + 2),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Opacity(opacity: 0.18, child: Skeleton(width: 90, height: 12)),
          SizedBox(height: AppSpace.md),
          Opacity(opacity: 0.18, child: Skeleton(width: 190, height: 30)),
        ]),
      ),
      const SizedBox(height: AppSpace.xl),
      Row(children: [Expanded(child: tile()), const SizedBox(width: AppSpace.sm), Expanded(child: tile())]),
      const SizedBox(height: AppSpace.sm),
      Row(children: [Expanded(child: tile()), const SizedBox(width: AppSpace.sm), Expanded(child: tile())]),
    ]);
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({required this.insight, required this.onAction});
  final Insight insight;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final ins = insight;
    final color = ins.tone == 'neutral' ? AppColors.primary : kpiToneColor(ins.tone);
    final icon = switch (ins.tone) {
      'bad' => AppIcons.error,
      'warn' => AppIcons.warning,
      'good' => AppIcons.checkCircle,
      _ => AppIcons.insights,
    };
    final canOpen = ins.actionLabel != null && appRouteForWebHref(ins.actionHref) != null;
    return InkWell(
      onTap: canOpen ? onAction : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.md, AppSpace.md + 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: AppIconSize.sm + 1, color: color)),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ins.headline, style: AppText.bodyStrong),
              if (ins.detail.isNotEmpty) ...[const SizedBox(height: 2), Text(ins.detail, style: AppText.secondary)],
              if (canOpen) ...[
                const SizedBox(height: 6),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(ins.actionLabel!, style: AppText.label.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 2),
                  const Icon(AppIcons.chevronRight, size: AppIconSize.xs, color: AppColors.primary),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Quick actions ─────────────────────────────────────────────────────────

class _QuickAction {
  const _QuickAction(this.icon, this.label, this.route);
  final IconData icon;
  final String label;
  final String route;
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.access, required this.isEmployee});
  final Access access;

  /// Self-service shortcuts need an employee record linked to this login.
  final bool isEmployee;

  @override
  Widget build(BuildContext context) {
    final actions = [
      if (access.can(DocTypes.salesInvoices.createPermission)) const _QuickAction(AppIcons.invoice, 'New invoice', '/docs/sales-invoices/new'),
      if (access.can(DocTypes.purchaseOrders.createPermission)) const _QuickAction(AppIcons.cart, 'Purchase order', '/docs/purchase-orders/new'),
      if (access.can(PaymentTypes.receipts.createPermission)) const _QuickAction(AppIcons.moneyIn, 'Record receipt', '/pay/receipts/new'),
      if (access.can(PaymentTypes.payments.createPermission)) const _QuickAction(AppIcons.moneyOut, 'Record payment', '/pay/payments/new'),
      if (access.canAny(['inventory.view', 'report-stock-summary.view'])) const _QuickAction(AppIcons.package, 'View stock', '/stock'),
      if (access.canAny(['items.view', 'inventory.view'])) const _QuickAction(AppIcons.scan, 'Scan barcode', '/scan'),
      if (isEmployee && access.can(SelfPerms.leave)) const _QuickAction(AppIcons.leave, 'Apply leave', '/hr/me/leave/apply'),
      if (isEmployee && access.can(SelfPerms.claims)) const _QuickAction(AppIcons.receipt, 'New claim', '/hr/me/claims'),
      if (access.can(Masters.hrEmployees.viewPermission)) const _QuickAction(AppIcons.employee, 'Employees', '/masters/hr-employees'),
      if (access.can(Masters.hrHolidays.viewPermission)) const _QuickAction(AppIcons.holiday, 'Holidays', '/masters/hr-holidays'),
      if (access.hasHrms && (access.canAny(PayrollPerms.any) || (isEmployee && access.can(SelfPerms.payslips))))
        _QuickAction(AppIcons.payroll, access.canAny(PayrollPerms.any) ? 'Payroll' : 'Payslips', '/payroll'),
      const _QuickAction(AppIcons.approvals, 'Approvals', '/approvals'),
    ];
    // Two rows at most; Approvals (always last) stays visible.
    final shown = actions.length <= 8 ? actions : [...actions.take(7), actions.last];
    // Tabs switch branch; everything else is pushed over Home.
    const tabRoutes = {'/approvals', '/payroll'};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader('Quick actions'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth / 4;
            return Wrap(children: [
              for (final a in shown)
                SizedBox(
                  width: w,
                  child: _ActionButton(action: a, onTap: () => tabRoutes.contains(a.route) ? context.go(a.route) : context.push(a.route)),
                ),
            ]);
          }),
        ),
      ),
    ]);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action, required this.onTap});
  final _QuickAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.94,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.control,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: 2),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(16)),
                child: Icon(action.icon, color: AppColors.primary, size: AppIconSize.md),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(action.label, style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w500, height: 1.25), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Recent invoices ───────────────────────────────────────────────────────

class _RecentInvoices extends ConsumerWidget {
  const _RecentInvoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_recentInvoicesProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('Recent invoices', action: 'View all', onAction: () => context.push('/docs/sales-invoices')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: async.when(
          loading: () => const AppCard(child: Column(children: [Skeleton(height: 14), SizedBox(height: 14), Skeleton(height: 14), SizedBox(height: 14), Skeleton(height: 14)])),
          error: (e, _) => AppCard(padding: EdgeInsets.zero, child: ErrorState(error: e, compact: true, onRetry: () => ref.invalidate(_recentInvoicesProvider))),
          data: (items) => items.isEmpty
              ? const AppCard(child: Row(children: [IconTile.neutral(AppIcons.invoice), SizedBox(width: AppSpace.md), Expanded(child: Text('No invoices yet. New invoices show up here.', style: AppText.secondary))]))
              : AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(indent: AppSpace.lg + 48),
                      _InvoiceRow(doc: items[i]),
                    ],
                  ]),
                ),
        ),
      ),
    ]);
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.doc});
  final DocumentRecord doc;

  @override
  Widget build(BuildContext context) {
    final status = doc.paymentStatus.isNotEmpty && doc.status != 'DRAFT' && doc.status != 'CANCELLED' ? doc.paymentStatus : doc.status;
    final party = doc.partyName.isEmpty ? doc.number : doc.partyName;
    return InkWell(
      onTap: () => context.push('/docs/sales-invoices/${doc.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: Row(children: [
          Avatar(party, size: 36),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(party, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 1),
              Text('${doc.number} · ${Dates.dayShort(doc.date)}', style: AppText.caption),
            ]),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(Money.format(doc.grandTotal), style: AppText.figureSmall),
            const SizedBox(height: 4),
            StatusBadge(status, dense: true),
          ]),
        ]),
      ),
    );
  }
}

// ── Activity ──────────────────────────────────────────────────────────────

/// The newest notices, as a timeline. Hidden when there are none.
class _Activity extends ConsumerWidget {
  const _Activity();

  Future<void> _open(BuildContext context, WidgetRef ref, AppNotification n) async {
    if (!n.read) {
      ref.read(notificationRepositoryProvider).markRead([n.id]).then((_) {
        ref.invalidate(unreadNotificationsProvider);
        ref.invalidate(_activityProvider);
      }).ignore();
    }
    final route = appRouteForWebHref(n.href);
    if (route == null) {
      Toast.show(context, 'This one opens on the NEXORA website only.');
      return;
    }
    await context.push<bool>(route);
    ref.invalidate(approvalCountsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(_activityProvider).value;
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('Activity', action: 'All notices', onAction: () async {
        await context.push('/notifications');
        ref.invalidate(_activityProvider);
        ref.invalidate(unreadNotificationsProvider);
      }),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Column(children: [
            for (var i = 0; i < items.length; i++) _ActivityRow(n: items[i], last: i == items.length - 1, onTap: () => _open(context, ref, items[i])),
          ]),
        ),
      ),
    ]);
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.n, required this.last, required this.onTap});
  final AppNotification n;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (n.kind) {
      'APPROVAL_PENDING' => (AppIcons.hourglass, AppColors.warning, AppColors.warningBg),
      'APPROVAL_DECIDED' => (AppIcons.checkCircle, AppColors.success, AppColors.successBg),
      'APPROVAL_COMMENT' => (AppIcons.chat, AppColors.info, AppColors.infoBg),
      _ => (AppIcons.bell, AppColors.textSecondary, AppColors.surfaceSunken),
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 0),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Timeline rail: dot + connecting line.
            SizedBox(
              width: 32,
              child: Column(children: [
                const SizedBox(height: AppSpace.md),
                Container(width: 32, height: 32, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: AppIconSize.sm, color: color)),
                if (!last) Expanded(child: Container(width: 1.5, margin: const EdgeInsets.only(top: 4), color: AppColors.divider)),
              ]),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(n.title, style: n.read ? AppText.body.copyWith(fontWeight: FontWeight.w500) : AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: AppSpace.sm),
                    Text(Dates.relative(n.at), style: AppText.caption),
                  ]),
                  if (n.body.isNotEmpty) ...[const SizedBox(height: 2), Text(n.body, style: AppText.secondary, maxLines: 2, overflow: TextOverflow.ellipsis)],
                ]),
              ),
            ),
            if (!n.read) ...[
              const SizedBox(width: AppSpace.sm),
              Padding(padding: const EdgeInsets.only(top: 22), child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle))),
            ],
          ]),
        ),
      ),
    );
  }
}
