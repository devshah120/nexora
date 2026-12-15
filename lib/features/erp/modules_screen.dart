import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/me.dart';
import '../../core/auth/session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/states.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';
import '../hr/data/hr_repository.dart';
import '../hr/presentation/attendance_sheet_screen.dart';
import '../ops/admin_ops.dart';
import '../ops/directory_op.dart';
import '../ops/finance_ops.dart';
import '../ops/hr_ops.dart';
import '../ops/op.dart';
import '../ops/payroll_ops.dart';
import '../payroll/payroll_repository.dart';
import '../settings/settings_screens.dart';
import '../../core/theme/app_icons.dart';

class ModuleEntry {
  const ModuleEntry(this.label, this.icon, this.route, {this.anyOf = const [], this.keywords = '', this.visible});
  final String label;
  final IconData icon;
  final String route;

  /// Shown when the user holds any of these permissions (empty = always).
  final List<String> anyOf;
  final String keywords;
  final bool Function(Me me)? visible;

  bool allowed(Me me) => (anyOf.isEmpty || me.access.canAny(anyOf)) && (visible?.call(me) ?? true);
}

class ModuleSection {
  const ModuleSection(this.title, this.icon, this.entries, {this.product});
  final String title;
  final IconData icon;
  final List<ModuleEntry> entries;
  final String? product;
}

ModuleEntry _doc(DocType t) => ModuleEntry(t.title, t.icon, '/docs/${t.key}', anyOf: [t.viewPermission], keywords: '${t.label} ${t.key}');
ModuleEntry _master(MasterType m, {String? label}) => ModuleEntry(label ?? m.title, m.icon, '/masters/${m.key}', anyOf: [m.viewPermission], keywords: m.key);
ModuleEntry _report(String key, String label, IconData icon, {List<String> extra = const []}) => ModuleEntry(label, icon, '/reports/$key', anyOf: ['report-$key.view', ...extra], keywords: 'report $key');

ModuleEntry _op(OpModule m, {String? label}) => ModuleEntry(label ?? m.title, m.icon, '/ops/${m.key}', anyOf: m.anyOf, keywords: '${m.singular} ${m.keywords}');
ModuleEntry _settings(String key, String label, IconData icon) => ModuleEntry(label, icon, '/settings/$key', anyOf: [?FormCatalog.current.settings[key]?.viewPermission], keywords: 'settings defaults $key');
ModuleEntry _sheet(AttendanceKind k, String label, IconData icon) => ModuleEntry(label, icon, '/hr/attendance/${k.name}', anyOf: ['${k.module}.view'], keywords: 'mark attendance present absent muster');
ModuleEntry _assign(AssignKind k, IconData icon) => ModuleEntry(k.title, icon, '/hr/assign/${k.name}', anyOf: ['${k.module}.view'], keywords: 'assign bulk');

/// The app's module map. Mirrors the web sidebar (`navigation.ts`) and its
/// permission keys, limited to what the mobile app implements.
final moduleSections = <ModuleSection>[
  ModuleSection('Sales', AppIcons.sales, [for (final t in DocTypes.sales) _doc(t), _master(Masters.salesTerms)], product: 'ERP'),
  ModuleSection('Purchase', AppIcons.cart, [for (final t in DocTypes.purchase) _doc(t), _master(Masters.purchaseTerms)], product: 'ERP'),
  ModuleSection('Inventory', AppIcons.package, [
    _master(Masters.items),
    const ModuleEntry('Stock on Hand', AppIcons.warehouse, '/stock', anyOf: ['inventory.view', 'report-stock-summary.view'], keywords: 'stock balance quantity value'),
    const ModuleEntry('Low Stock', AppIcons.warning, '/stock?stockFilter=LOW', anyOf: ['inventory.view', 'report-stock-summary.view'], keywords: 'reorder low stock'),
    _op(stockAuditsOp),
    _report('stock-ledger', 'Stock Movements', AppIcons.swapVertical),
    const ModuleEntry('Scan Barcode', AppIcons.scan, '/scan', anyOf: ['items.view', 'inventory.view'], keywords: 'barcode scan sku lookup'),
    _master(Masters.categories),
    _master(Masters.brands),
    _master(Masters.units),
    _master(Masters.categoryVariants),
    _master(Masters.comboProducts),
    _master(Masters.warehouses),
  ], product: 'ERP'),
  ModuleSection('Finance & Accounting', AppIcons.bank, [
    ModuleEntry(PaymentTypes.receipts.title, PaymentTypes.receipts.icon, '/pay/receipts', anyOf: [PaymentTypes.receipts.viewPermission], keywords: 'receipt money in collection'),
    ModuleEntry(PaymentTypes.payments.title, PaymentTypes.payments.icon, '/pay/payments', anyOf: [PaymentTypes.payments.viewPermission], keywords: 'payment money out vendor'),
    _op(expensesOp),
    _op(vouchersOp),
    const ModuleEntry('Outstanding Receivables', AppIcons.receivable, '/docs/sales-invoices?outstanding=true', anyOf: ['sales-invoices.view'], keywords: 'receivable due unpaid'),
    const ModuleEntry('Outstanding Payables', AppIcons.payable, '/docs/purchase-invoices?outstanding=true', anyOf: ['purchase-invoices.view'], keywords: 'payable due bills'),
    _report('trial-balance', 'Trial Balance', AppIcons.balance),
    _report('profit-and-loss', 'Profit & Loss', AppIcons.profitLoss),
    _report('general-ledger', 'General Ledger', AppIcons.ledger),
    _master(Masters.chartOfAccounts),
    _master(Masters.bankAccounts),
    _master(Masters.taxRates),
    _master(Masters.paymentTerms),
    _master(Masters.additionalCharges),
    const ModuleEntry('All Reports', AppIcons.report, '/reports', keywords: 'reports gst register'),
  ], product: 'ERP'),
  const ModuleSection('Point of Sale', AppIcons.store, [
    ModuleEntry("Counter Bills", AppIcons.receipt, '/pos/bills', anyOf: ['pos-bills.view', 'pos.view'], keywords: 'pos bills today counter'),
  ], product: 'ERP'),
  ModuleSection('Parties & Locations', AppIcons.folders, [
    _master(Masters.customers),
    _master(Masters.vendors),
    _master(Masters.agents),
    _master(Masters.transporters),
    _master(Masters.branches),
    _master(Masters.departments),
  ], product: 'ERP'),
  ModuleSection('Engagement', AppIcons.loyalty, [
    _master(Masters.coupons),
    _master(Masters.memberships),
    _master(Masters.discounts),
    _master(Masters.loyaltyPrograms),
    _master(Masters.feedback),
  ], product: 'ERP'),
  ModuleSection('My Workspace', AppIcons.employee, [
    ModuleEntry('Overview', AppIcons.today, '/hr/me', anyOf: const [SelfPerms.overview], visible: (me) => me.isEmployee, keywords: 'punch check in'),
    ModuleEntry('My Attendance', AppIcons.calendarMonth, '/hr/me/attendance', anyOf: const [SelfPerms.attendance], visible: (me) => me.isEmployee, keywords: 'correction regularization'),
    ModuleEntry('My Leave', AppIcons.leave, '/hr/me/leave', anyOf: const [SelfPerms.leave], visible: (me) => me.isEmployee, keywords: 'apply leave balance'),
    ModuleEntry('My Payslips', AppIcons.payslip, '/hr/me/payslips', anyOf: const [SelfPerms.payslips], visible: (me) => me.isEmployee, keywords: 'salary slip'),
    ModuleEntry('My Claims', AppIcons.receipt, '/hr/me/claims', anyOf: const [SelfPerms.claims], visible: (me) => me.isEmployee, keywords: 'expense travel medical reimbursement'),
    ModuleEntry('My Advances', AppIcons.savings, '/hr/me/advances', anyOf: const [SelfPerms.advances], visible: (me) => me.isEmployee, keywords: 'loan advance emi'),
    ModuleEntry('Team Approvals', AppIcons.team, '/hr/me/team', anyOf: const [SelfPerms.team], visible: (me) => me.isEmployee && me.directReports > 0, keywords: 'manager approve team leave correction'),
  ], product: 'HRMS'),
  ModuleSection('People', AppIcons.people, [
    _op(directoryOp),
    _master(Masters.hrEmployees),
    _master(Masters.hrDepartments),
    _master(Masters.hrDesignations),
    _master(Masters.hrGrades),
    _master(Masters.hrAnnouncements),
  ], product: 'HRMS'),
  ModuleSection('Attendance & Leave', AppIcons.clock, [
    _sheet(AttendanceKind.daily, 'Daily Attendance', AppIcons.approvals),
    _sheet(AttendanceKind.monthly, 'Monthly Attendance', AppIcons.calendarMonth),
    _op(correctionsOp),
    _op(leavesOp),
    _op(leaveBalancesOp),
    _master(Masters.hrShifts),
    _assign(AssignKind.shiftEmployees, AppIcons.shiftAssign),
    _master(Masters.hrHolidays),
    _master(Masters.hrHolidayCalendars),
    _assign(AssignKind.holidays, AppIcons.eventAvailable),
    _master(Masters.hrLeaveTypes),
    _master(Masters.hrLeaveGroups),
    _master(Masters.hrGradeLeaveGroups),
    _master(Masters.hrAttendanceReasons),
    _settings('attendance-regularization', 'Regularization Policy', AppIcons.rule),
  ], product: 'HRMS'),
  ModuleSection('Payroll', AppIcons.payroll, [
    const ModuleEntry('Payroll Runs', AppIcons.payroll, '/payroll-runs', anyOf: PayrollPerms.any, keywords: 'generate approve disburse rollback salary'),
    const ModuleEntry('Variable Pay', AppIcons.tune, '/payroll-variables', anyOf: ['hr-variable-pay.view'], keywords: 'bonus incentive deduction monthly'),
    _op(holdsOp),
    _op(dayArrearsOp),
    _op(incrementArrearsOp),
    _op(daArrearsOp),
    _op(fnfOp),
    _master(Masters.hrPayComponents),
    _master(Masters.hrSalaryStructures),
    _master(Masters.hrPtSlabs),
    _master(Masters.hrIncentiveMatrices),
    _settings('hr-payroll-settings', 'Payroll Settings', AppIcons.settings),
    _settings('hr-pf-settings', 'PF Settings', AppIcons.savings),
    _settings('hr-esic-settings', 'ESIC Settings', AppIcons.health),
  ], product: 'HRMS'),
  ModuleSection('Claims & Advances', AppIcons.invoice, [_op(claimsOp), _op(claimSettlementOp), _op(loanRequestsOp), _op(loansOp)], product: 'HRMS'),
  ModuleSection('Contract Labour', AppIcons.labour, [
    _master(Masters.hrContractors),
    _master(Masters.hrContractWorkers),
    _sheet(AttendanceKind.labourDaily, 'Labour Attendance', AppIcons.approvals),
    _sheet(AttendanceKind.labourMonthly, 'Labour Monthly Attendance', AppIcons.calendarMonth),
    _assign(AssignKind.shiftContractors, AppIcons.shiftAssign),
    _op(labourPayrollOp),
    _master(Masters.hrLabourIncentiveMatrices),
  ], product: 'HRMS'),
  ModuleSection('Talent & Assets', AppIcons.talent, [
    _master(Masters.hrJobOpenings),
    _master(Masters.hrCandidates),
    _master(Masters.hrAppraisals),
    _master(Masters.hrAssets),
    _op(assetAllocationOp),
    _op(assetReturnOp),
  ], product: 'HRMS'),
  ModuleSection('Admin & Setup', AppIcons.admin, [
    _op(usersOp),
    _op(rolesOp),
    _op(approvalGroupsOp),
    const ModuleEntry('Business Profile', AppIcons.business, '/settings/business', anyOf: ['settings.view', 'settings.edit'], keywords: 'company gstin address logo'),
    const ModuleEntry('Numbering Series', AppIcons.hash, '/settings/numbering', anyOf: ['document-prefixes.view'], keywords: 'prefix invoice number'),
    _op(financialYearsOp),
    _op(activityOp),
  ]),
  ModuleSection('Defaults', AppIcons.tune, [
    _settings('items', 'Product Defaults', AppIcons.apparel),
    _settings('sales', 'Selling Defaults', AppIcons.sales),
    _settings('purchase', 'Buying Defaults', AppIcons.cart),
    _settings('pos', 'Counter Defaults', AppIcons.store),
    _settings('notifications', 'Alerts', AppIcons.bell),
  ], product: 'ERP'),
];

class ModulesScreen extends ConsumerStatefulWidget {
  const ModulesScreen({super.key});

  @override
  ConsumerState<ModulesScreen> createState() => _ModulesScreenState();
}

/// Which product's sections to show when the workspace has both.
enum _Product { all, erp, hr }

class _ModulesScreenState extends ConsumerState<ModulesScreen> {
  String _q = '';
  _Product _product = _Product.all;

  /// Sections the user opened past their first six entries.
  final _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const Scaffold(body: SkeletonList());
    final access = me.access;
    final both = access.hasErp && access.hasHrms;
    final q = _q.toLowerCase();

    final sections = <ModuleSection>[];
    for (final s in moduleSections) {
      if (s.product != null && !access.products.contains(s.product)) continue;
      if (both && _product == _Product.erp && s.product == 'HRMS') continue;
      if (both && _product == _Product.hr && s.product == 'ERP') continue;
      final entries = s.entries.where((e) => e.allowed(me) && (q.isEmpty || '${e.label} ${e.keywords} ${s.title}'.toLowerCase().contains(q))).toList();
      if (entries.isNotEmpty) sections.add(ModuleSection(s.title, s.icon, entries, product: s.product));
    }
    final total = sections.fold<int>(0, (a, s) => a + s.entries.length);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xxxl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: const Text('Modules', style: AppText.pageTitle)),
                const SizedBox(height: 2),
                Text(
                  q.isEmpty ? 'Everything you can open in ${me.business?.name ?? 'your workspace'}' : '$total ${total == 1 ? 'match' : 'matches'}',
                  style: AppText.secondary,
                ),
                const SizedBox(height: AppSpace.lg),
                SearchField(hint: 'Find a module or report', onChanged: (v) => setState(() => _q = v)),
              ]),
            ),
            if (both && q.isEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              ChoiceChips<_Product>(
                options: _Product.values,
                selected: _product,
                labelOf: (p) => switch (p) { _Product.all => 'All', _Product.erp => 'ERP', _Product.hr => 'HR & Payroll' },
                onSelected: (p) => setState(() => _product = p),
              ),
            ],
            if (sections.isEmpty)
              EmptyState(
                icon: q.isEmpty ? AppIcons.modules : AppIcons.searchOff,
                title: q.isEmpty ? 'No modules yet' : 'No match for "$_q"',
                message: q.isEmpty ? 'Ask your administrator for access to the modules you work with.' : 'Try another word, like "invoice", "leave" or "stock".',
              )
            else if (q.isNotEmpty)
              // Searching: one flat list, each result naming its section.
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, 0),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final (i, (s, e)) in [for (final s in sections) for (final e in s.entries) (s, e)].indexed) ...[
                      if (i > 0) const Divider(indent: 64),
                      _EntryRow(entry: e, section: s.title),
                    ],
                  ]),
                ),
              )
            else
              for (final (i, s) in sections.indexed)
                FadeSlideIn(
                  index: i,
                  child: _SectionBlock(
                    section: s,
                    expanded: _expanded.contains(s.title),
                    onToggle: () => setState(() => _expanded.contains(s.title) ? _expanded.remove(s.title) : _expanded.add(s.title)),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// One section: a heading with its icon and count, then its entries as a
/// three-column launcher grid (first six, "Show all" for the rest).
class _SectionBlock extends StatelessWidget {
  const _SectionBlock({required this.section, required this.expanded, required this.onToggle});
  final ModuleSection section;
  final bool expanded;
  final VoidCallback onToggle;

  static const _collapsed = 6;

  @override
  Widget build(BuildContext context) {
    final entries = section.entries;
    final canExpand = entries.length > _collapsed;
    final shown = expanded || !canExpand ? entries : entries.take(_collapsed).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xl, AppSpace.gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm + 2, left: 2),
          child: Row(children: [
            Icon(section.icon, size: AppIconSize.sm, color: AppColors.textTertiary),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Semantics(header: true, child: Text(section.title, style: AppText.headline))),
            Text('${entries.length}', style: AppText.caption.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.sm, AppSpace.xs, AppSpace.xs),
          child: Column(children: [
            LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth / 3;
              return AnimatedSize(
                duration: AppMotion.of(context, AppMotion.base),
                curve: AppMotion.curve,
                alignment: Alignment.topCenter,
                child: Wrap(children: [for (final e in shown) SizedBox(width: w, child: _EntryTile(entry: e))]),
              );
            }),
            if (canExpand) ...[
              const Divider(indent: AppSpace.md, endIndent: AppSpace.md),
              TextButton(
                onPressed: onToggle,
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44), textStyle: AppText.label.copyWith(fontWeight: FontWeight.w600)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(expanded ? 'Show less' : 'Show all ${entries.length}'),
                  const SizedBox(width: 4),
                  AnimatedRotation(turns: expanded ? 0.5 : 0, duration: AppMotion.of(context, AppMotion.base), child: const Icon(AppIcons.chevronDown, size: AppIconSize.sm)),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Launcher tile: icon chip above a two-line label.
class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});
  final ModuleEntry entry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: entry.label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.94,
        child: InkWell(
          onTap: () => context.push(entry.route),
          borderRadius: AppRadius.control,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.md, AppSpace.xs, AppSpace.md),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColors.surfaceSunken.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(16)),
                child: Icon(entry.icon, color: AppColors.textPrimary, size: AppIconSize.md),
              ),
              const SizedBox(height: AppSpace.sm),
              SizedBox(
                height: 32,
                child: Text(entry.label, style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w500, height: 1.3), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Search result row: entry, with the section it lives in.
class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.section});
  final ModuleEntry entry;
  final String section;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push(entry.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: Row(children: [
          IconTile.neutral(entry.icon, size: 36),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(entry.label, style: AppText.bodyStrong),
              Text(section, style: AppText.caption),
            ]),
          ),
          const Icon(AppIcons.chevronRight, color: AppColors.textTertiary, size: AppIconSize.sm),
        ]),
      ),
    );
  }
}
