import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Salary advances and loans. A request is only issued once HR approves it;
/// repayments are recovered by payroll (figures come from the server).
class MyAdvancesScreen extends ConsumerStatefulWidget {
  const MyAdvancesScreen({super.key});

  @override
  ConsumerState<MyAdvancesScreen> createState() => _MyAdvancesScreenState();
}

class _MyAdvancesScreenState extends ConsumerState<MyAdvancesScreen> {
  final _list = PagedListController();

  Future<void> _withdraw(LoanRow l) async {
    if (!await confirmSheet(context, title: 'Withdraw ${l.number}?', message: 'The request for ${Money.format(l.amount)} is taken back.', confirmLabel: 'Withdraw request', destructive: true)) return;
    try {
      final msg = await ref.read(hrSelfRepositoryProvider).withdrawAdvance(l.id);
      if (mounted) Toast.success(context, msg ?? 'Withdrawn');
      _list.reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrSelfRepositoryProvider);
    return Scaffold(
      appBar: const AppTopBar(title: Text('My advances')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await showAppSheet<bool>(context, builder: (_) => const _RequestSheet());
          if (ok == true) _list.reload();
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(AppIcons.add),
        label: const Text('Request advance'),
      ),
      body: PagedListView<LoanRow>(
        controller: _list,
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96),
        fetch: (page) => repo.loans(page: page),
        emptyIcon: AppIcons.savings,
        emptyTitle: 'No advances or loans',
        emptyMessage: 'Ask for a salary advance; HR reviews it before anything is issued.',
        itemBuilder: (context, l) => AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${statusLabel(l.loanType)} · ${l.number}', style: AppText.caption.copyWith(color: AppColors.textSecondary))),
              StatusBadge(l.status, dense: true),
            ]),
            const SizedBox(height: 4),
            Text(Money.format(l.amount), style: AppText.figure),
            const SizedBox(height: AppSpace.sm),
            KeyValueRow('Monthly instalment', Money.format(l.emiAmount)),
            if (l.status == 'ACTIVE' || l.status == 'CLOSED') ...[
              KeyValueRow('Repaid', Money.format(l.repaidAmount)),
              KeyValueRow('Outstanding', Money.format(l.outstanding), emphasize: !Money.isZero(l.outstanding)),
              if (l.instalmentsLeft > 0) KeyValueRow('Instalments left', '${l.instalmentsLeft}'),
            ],
            if (l.reason.isNotEmpty) Text(l.reason, style: AppText.caption),
            if (l.decisionNote.isNotEmpty) Text('HR: ${l.decisionNote}', style: AppText.caption.copyWith(color: AppColors.textSecondary)),
            if (l.status == 'REQUESTED') Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _withdraw(l), child: const Text('Withdraw'))),
          ]),
        ),
      ),
    );
  }
}

class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  String _type = 'ADVANCE';
  final _amount = TextEditingController();
  final _emi = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _amount.dispose();
    _emi.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = Money.normalizeInput(_amount.text);
    final emi = Money.normalizeInput(_emi.text);
    final e = <String, String>{
      if (!Money.isValidInput(amount)) 'amount': 'Enter an amount like 20000',
      if (!Money.isValidInput(emi)) 'emiAmount': 'Enter the monthly instalment',
    };
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      // "Instalment is more than the amount" is checked by the server (decimal maths).
      final msg = await ref.read(hrSelfRepositoryProvider).requestAdvance(loanType: _type, amount: amount, emiAmount: emi, reason: _reason.text.trim());
      if (!mounted) return;
      Toast.success(context, msg ?? 'Request sent to HR');
      Navigator.pop(context, true);
    } on ApiException catch (ex) {
      if (mounted) setState(() => _errors = {...ex.fieldErrors, '_': ex.displayMessage});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Request an advance', style: AppText.title),
        if (_errors['_'] != null) ...[const SizedBox(height: AppSpace.sm), Text(_errors['_']!, style: AppText.secondary.copyWith(color: AppColors.danger))],
        const SizedBox(height: AppSpace.lg),
        ChoiceChips<String>(padding: EdgeInsets.zero, options: const ['ADVANCE', 'LOAN'], selected: _type, labelOf: (s) => s == 'ADVANCE' ? 'Salary advance' : 'Loan', onSelected: (s) => setState(() => _type = s)),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Amount', required: true, controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: decimal, prefixIcon: AppIcons.rupee, errorText: _errors['amount']),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Monthly instalment', required: true, controller: _emi, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: decimal, prefixIcon: AppIcons.rupee, errorText: _errors['emiAmount'], helper: 'Recovered from your salary each month once issued.'),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Reason', controller: _reason, maxLines: 3, minLines: 2, maxLength: 500, textCapitalization: TextCapitalization.sentences),
        const SizedBox(height: AppSpace.xl),
        AppButton(label: 'Send to HR', expand: true, loading: _busy, onPressed: _submit),
      ]),
    );
  }
}
