import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/components/pdf_open.dart';
import '../../shared/forms/form_scaffold.dart';
import '../ops/op.dart';
import '../ops/op_screens.dart';
import 'payroll_actions.dart';
import 'payroll_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// One payroll run: totals, every payslip, the combined payslip PDF, and the
/// steps the user may take it through.
class PayrollRunScreen extends ConsumerStatefulWidget {
  const PayrollRunScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PayrollRunScreen> createState() => _PayrollRunScreenState();
}

class _PayrollRunScreenState extends ConsumerState<PayrollRunScreen> {
  String _q = '';
  bool _downloading = false;
  bool _approving = false;

  Future<void> _act(OpAction a, PayrollRun r) async {
    if (!await runOpAction(context, ref, a, r.j) || !mounted) return;
    // A held deletion leaves the draft where it is; a done one removes it.
    a.closes ? context.pop(true) : ref.invalidate(payrollRunProvider(widget.id));
  }

  Future<void> _approve(PayrollRun r) async {
    if (!await confirmSheet(context, title: 'Approve ${r.period}?', message: 'Net pay ${Money.format(r.net)} for ${r.employees} employee(s). Attendance and leave of the month are locked, and loan instalments and claims are settled.', confirmLabel: 'Approve')) return;
    setState(() => _approving = true);
    try {
      final res = await approvePayroll(ref.read(apiClientProvider), r.id, (message) async => mounted && await confirmSheet(context, title: 'Pay unmarked days?', message: message, confirmLabel: 'Pay them as present'));
      if (!mounted) return;
      announce(context, res, 'Payroll approved');
      ref.invalidate(payrollRunProvider(widget.id));
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _approving = false);
    }
  }

  Future<void> _pdf(RunDetail d) async {
    setState(() => _downloading = true);
    await openPdf(context, () => ref.read(payrollRepositoryProvider).runPdf(d.run.id), 'payslips-${d.run.period}');
    if (mounted) setState(() => _downloading = false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(payrollRunProvider(widget.id));
    final access = ref.watch(accessProvider);
    final run = async.value?.run;
    final actions = run == null ? const <OpAction>[] : [for (final a in payrollRunActions) if (opAllowed(a, access, run.j)) a];
    final menu = [for (final a in actions) if (!a.primary) a];
    final buttons = <Widget>[
      if (run != null && run.status == 'DRAFT' && access.can('hr-payroll-approve.approve')) AppButton(label: 'Approve', expand: true, loading: _approving, onPressed: () => _approve(run)),
      for (final a in actions) if (a.primary) AppButton(label: a.label, expand: true, onPressed: () => _act(a, run!)),
    ];
    return Scaffold(
      appBar: AppTopBar(title: Text(run?.period ?? 'Payroll'), actions: [
        if (menu.isNotEmpty)
          PopupMenuButton<OpAction>(
            tooltip: 'More',
            icon: const Icon(AppIcons.moreVert),
            onSelected: (a) => _act(a, run!),
            itemBuilder: (_) => [for (final a in menu) PopupMenuItem(value: a, child: Text(a.label, style: a.danger ? const TextStyle(color: AppColors.danger) : null))],
          ),
      ]),
      bottomNavigationBar: buttons.isEmpty ? null : BottomActions(children: buttons),
      body: AsyncView<RunDetail>(
        value: async,
        onRetry: () => ref.invalidate(payrollRunProvider(widget.id)),
        builder: (d) {
          final r = d.run;
          final q = _q.toLowerCase();
          final slips = d.payslips.where((s) => q.isEmpty || '${s.name} ${s.code} ${s.department}'.toLowerCase().contains(q)).toList();
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(payrollRunProvider(widget.id)),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
              children: [
                RecordHeader(title: r.period, subtitle: '${r.number} · ${r.employees} employees', icon: AppIcons.payroll, badge: StatusBadge(r.status), amount: Money.format(r.net), amountLabel: 'Net pay'),
                const SizedBox(height: AppSpace.md),
                SectionCard(title: 'Totals', children: [
                  KeyValueRow('Gross earnings', Money.format(r.gross)),
                  if (!Money.isZero(r.reimbursements)) KeyValueRow('Reimbursements', Money.format(r.reimbursements)),
                  KeyValueRow('Deductions', Money.format(r.deductions)),
                  KeyValueRow('Employer contributions', Money.format(r.employerContribution)),
                  const Divider(height: AppSpace.lg),
                  KeyValueRow('Net pay', Money.format(r.net), emphasize: true),
                ]),
                const SizedBox(height: AppSpace.md),
                SectionCard(title: 'Status', children: [
                  if (r.approvedAt != null) KeyValueRow('Approved', Dates.dayTime(r.approvedAt)),
                  if (r.paidAt != null) KeyValueRow('Paid', Dates.dayTime(r.paidAt)),
                  if (r.paymentReference.isNotEmpty) KeyValueRow('Payment reference', r.paymentReference),
                  if (r.unmarkedDaysPaid > 0) KeyValueRow('Unmarked days paid as present', '${r.unmarkedDaysPaid}'),
                  if (r.cancelReason.isNotEmpty) KeyValueRow('Cancellation reason', r.cancelReason),
                  if (r.approvedAt == null && r.paidAt == null) const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Draft: check the payslips, then approve it.', style: AppText.secondary)),
                ]),
                if (d.onHold.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  SectionCard(title: 'Salary on hold (${d.onHold.length})', children: [
                    for (final h in d.onHold) KeyValueRow(h.str('name'), h.str('reason')),
                  ]),
                ],
                if (r.status != 'CANCELLED' && d.payslips.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  AppButton.secondary(label: 'Download all payslips (PDF)', icon: AppIcons.pdf, expand: true, loading: _downloading, onPressed: () => _pdf(d)),
                ],
                SectionHeader('Payslips (${d.payslips.length})', padding: const EdgeInsets.fromLTRB(0, AppSpace.xl, 0, AppSpace.sm)),
                if (d.payslips.length > 6) ...[SearchField(hint: 'Find an employee', onChanged: (v) => setState(() => _q = v)), const SizedBox(height: AppSpace.sm)],
                if (slips.isEmpty) const EmptyState(icon: AppIcons.personSearch, title: 'No payslips match'),
                for (final s in slips)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: ListRow(
                      onTap: () => showAppSheet<void>(context, builder: (_) => _SlipSheet(slip: s)),
                      leading: Avatar(s.name, size: 38),
                      title: s.name,
                      subtitle: [s.code, s.designation, s.department].where((x) => x.isNotEmpty).join(' · '),
                      meta: '${formatQty(s.payableDays)} of ${formatQty(s.daysInMonth)} days${s.lopDays > 0 ? ' · LOP ${formatQty(s.lopDays)}' : ''}',
                      trailingTop: Text(Money.format(s.net), style: AppText.figureSmall),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SlipSheet extends ConsumerWidget {
  const _SlipSheet({required this.slip});
  final RunPayslip slip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget lines(String title, List<Json> rows) => rows.isEmpty
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: AppSpace.md),
            Text(title.toUpperCase(), style: AppText.overline),
            for (final l in rows) KeyValueRow(l.str('label', l.str('code')), Money.format(l.money('amount'))),
          ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Avatar(slip.name, size: 44),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(slip.name, style: AppText.title),
              Text([slip.code, slip.designation].where((x) => x.isNotEmpty).join(' · '), style: AppText.secondary),
            ]),
          ),
        ]),
        lines('Earnings', slip.earnings),
        lines('Deductions', slip.deductions),
        lines('Employer contributions', slip.employerContributions),
        const Divider(height: AppSpace.xl),
        KeyValueRow('Gross', Money.format(slip.gross)),
        if (!Money.isZero(slip.reimbursements)) KeyValueRow('Reimbursements', Money.format(slip.reimbursements)),
        KeyValueRow('Deductions', Money.format(slip.totalDeductions)),
        KeyValueRow('Net pay', Money.format(slip.net), emphasize: true),
        if (slip.netInWords.isNotEmpty) Text(slip.netInWords, style: AppText.caption),
        const SizedBox(height: AppSpace.lg),
        AppButton.secondary(
          label: 'Payslip PDF',
          icon: AppIcons.pdf,
          expand: true,
          onPressed: () => openPdf(context, () => ref.read(payrollRepositoryProvider).payslipPdf(slip.id), 'payslip-${slip.code}-${slip.name}'),
        ),
      ]),
    );
  }
}
