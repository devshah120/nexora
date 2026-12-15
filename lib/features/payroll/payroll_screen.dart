import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/components/new_button.dart';
import '../hr/data/hr_repository.dart';
import '../hr/presentation/my_payslips_screen.dart';
import '../ops/op_screens.dart';
import 'payroll_actions.dart';
import 'payroll_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// The Payroll tab. HR roles see payroll runs; an employee sees their own
/// payslips; someone with both gets a switch between the two.
class PayrollScreen extends ConsumerStatefulWidget {
  const PayrollScreen({super.key, this.initialStatus = ''});
  final String initialStatus;

  @override
  ConsumerState<PayrollScreen> createState() => _PayrollScreenState();
}

enum _View { runs, mine }

class _PayrollScreenState extends ConsumerState<PayrollScreen> {
  _View? _view;
  late String _status = widget.initialStatus;
  final _list = PagedListController();

  Future<void> _generate() async {
    if (await runOpAction(context, ref, generatePayroll, const {})) _list.reload();
  }

  Future<void> _open(PayrollRun r) async {
    await context.push('/payroll/${r.id}');
    _list.reload();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const Scaffold(body: SkeletonList());
    final canRuns = me.access.canAny(PayrollPerms.any);
    final canMine = me.isEmployee && me.access.can(SelfPerms.payslips);
    final view = _view ?? (canRuns ? _View.runs : _View.mine);

    // Tab root: large title. Opened from elsewhere (/payroll-runs): app bar with back.
    final pushed = GoRouter.of(context).canPop();
    if (!canRuns && !canMine) {
      return const Scaffold(
        appBar: AppTopBar(title: Text('Payroll')),
        body: EmptyState(icon: AppIcons.lock, title: 'No payroll access', message: 'Ask your administrator for payroll or payslip access.'),
      );
    }

    return Scaffold(
      appBar: pushed ? const AppTopBar(title: Text('Payroll')) : null,
      floatingActionButton: view == _View.runs && opAllowed(generatePayroll, me.access, const {}) ? NewButton(label: 'Generate', onPressed: _generate) : null,
      body: SafeArea(
        bottom: false,
        top: !pushed,
        child: Column(
          children: [
            if (!pushed) PageTitle('Payroll', subtitle: view == _View.runs ? 'Monthly runs for ${me.business?.name ?? 'your workspace'}' : 'Your salary slips'),
            if (canRuns && canMine)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.md),
                child: SegmentedButton<_View>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: _View.runs, label: Text('Payroll runs')),
                    ButtonSegment(value: _View.mine, label: Text('My payslips')),
                  ],
                  selected: {view},
                  onSelectionChanged: (s) => setState(() => _view = s.first),
                ),
              ),
            Expanded(child: view == _View.runs ? _runs() : const MyPayslipsBody()),
          ],
        ),
      ),
    );
  }

  Widget _runs() {
    final repo = ref.watch(payrollRepositoryProvider);
    return Column(
      children: [
        ChoiceChips<String>(
          options: const ['', 'DRAFT', 'APPROVED', 'PAID', 'CANCELLED'],
          selected: _status,
          labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s),
          onSelected: (s) => setState(() => _status = s),
        ),
        Expanded(
          child: PagedListView<PayrollRun>(
            controller: _list,
            queryKey: _status,
            padding: NewButton.listPadding,
            fetch: (page) => repo.runs(page: page, status: _status),
            emptyIcon: AppIcons.payroll,
            emptyTitle: 'No payroll runs',
            emptyMessage: 'Generate a month and it shows here as a draft.',
            itemBuilder: (context, r) => AppCard(
              onTap: () => _open(r),
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
                    child: Row(
                      children: [
                        const IconTile(AppIcons.calendar, size: 40),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.period, style: AppText.headline),
                              const SizedBox(height: 2),
                              Text('${r.number} · ${r.employees} employee${r.employees == 1 ? '' : 's'}', style: AppText.caption),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        StatusBadge(r.status, dense: true),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceMuted,
                      border: Border(top: BorderSide(color: AppColors.divider)),
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _Figure('Net pay', Money.format(r.net), strong: true)),
                        Expanded(child: _Figure('Gross', Money.format(r.gross))),
                        Expanded(child: _Figure('Deductions', Money.format(r.deductions))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppText.caption),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, style: strong ? AppText.figureSmall : AppText.mono),
      ),
    ],
  );
}
