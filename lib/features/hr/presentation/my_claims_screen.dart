import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../../../shared/components/date_field.dart';
import '../../../shared/components/pdf_open.dart';
import '../../../shared/forms/form_fields.dart';
import '../../ops/op_screens.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Expense claims (travel, medical, food, ...). Travel and medical claims
/// follow their own approval schemes when the workspace has set them up.
class MyClaimsScreen extends ConsumerStatefulWidget {
  const MyClaimsScreen({super.key});

  @override
  ConsumerState<MyClaimsScreen> createState() => _MyClaimsScreenState();
}

class _MyClaimsScreenState extends ConsumerState<MyClaimsScreen> {
  String _status = '';
  final _list = PagedListController();

  Future<void> _withdraw(ClaimRow c) async {
    if (!await confirmSheet(context, title: 'Withdraw ${c.number}?', message: '${c.description} · ${Money.format(c.amount)}', confirmLabel: 'Withdraw claim', destructive: true)) return;
    try {
      final msg = await ref.read(hrSelfRepositoryProvider).withdrawClaim(c.id);
      if (mounted) Toast.success(context, msg ?? 'Withdrawn');
      _list.reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _attach(ClaimRow c) async {
    if (await uploadPhoto(context, ref, HrSelfRepository.claimBillPath(c.id))) _list.reload();
  }

  Future<void> _new() async {
    final ok = await showAppSheet<bool>(context, builder: (_) => const _ClaimSheet());
    if (ok == true) _list.reload();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrSelfRepositoryProvider);
    return Scaffold(
      appBar: const AppTopBar(title: Text('My claims')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(AppIcons.add),
        label: const Text('New claim'),
      ),
      body: Column(children: [
        const SizedBox(height: AppSpace.xs),
        ChoiceChips<String>(options: const ['', 'PENDING', 'APPROVED', 'REIMBURSED', 'REJECTED'], selected: _status, labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s), onSelected: (s) => setState(() => _status = s)),
        Expanded(
          child: PagedListView<ClaimRow>(
            controller: _list,
            queryKey: _status,
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96),
            fetch: (page) => repo.claims(page: page, status: _status),
            emptyIcon: AppIcons.receipt,
            emptyTitle: 'No claims',
            emptyMessage: 'Submit travel, medical and other expenses for reimbursement.',
            itemBuilder: (context, c) => AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${statusLabel(c.category)} · ${c.number}', style: AppText.caption.copyWith(color: AppColors.textSecondary))),
                  StatusBadge(c.status, dense: true),
                ]),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(c.description, style: AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: AppSpace.sm),
                  Text(Money.format(c.amount), style: AppText.figureSmall),
                ]),
                const SizedBox(height: 4),
                Text(
                  [Dates.dayKeyLabel(c.claimDate), if (c.billReference.isNotEmpty) 'Bill ${c.billReference}', if (c.hasAttachment) 'Bill attached', if (c.settlementMode != null) 'Paid via ${statusLabel(c.settlementMode!)}'].join(' · '),
                  style: AppText.caption,
                ),
                if (c.decisionNote.isNotEmpty) ...[const SizedBox(height: 4), Text('Note: ${c.decisionNote}', style: AppText.caption.copyWith(color: AppColors.textSecondary))],
                if (c.hasAttachment || c.status == 'PENDING')
                  Wrap(alignment: WrapAlignment.end, children: [
                    if (c.hasAttachment) TextButton(onPressed: () => openDownload(context, () => repo.claimBill(c.id), 'bill-${c.number}', c.attachmentMime), child: const Text('Open bill')),
                    if (c.status == 'PENDING') TextButton(onPressed: () => _attach(c), child: Text(c.hasAttachment ? 'Replace bill' : 'Add bill photo')),
                    if (c.status == 'PENDING') TextButton(onPressed: () => _withdraw(c), child: const Text('Withdraw')),
                  ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ClaimSheet extends ConsumerStatefulWidget {
  const _ClaimSheet();

  @override
  ConsumerState<_ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends ConsumerState<_ClaimSheet> {
  DateTime _date = DateTime.now();
  String _category = 'TRAVEL';
  final _amount = TextEditingController();
  final _desc = TextEditingController();
  final _bill = TextEditingController();
  PickedPhoto? _photo;
  bool _busy = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _amount.dispose();
    _desc.dispose();
    _bill.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = Money.normalizeInput(_amount.text);
    final e = <String, String>{
      if (!Money.isValidInput(amount)) 'amount': 'Enter an amount like 850 or 850.50',
      if (_desc.text.trim().length < 3) 'description': 'Say what it was for',
    };
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(hrSelfRepositoryProvider);
      final (id, msg) = await repo.createClaim(claimDate: Dates.api(_date), category: _category, amount: amount, description: _desc.text.trim(), billReference: _bill.text.trim());
      // The claim exists now; a photo that fails can be added from the list.
      var said = msg ?? 'Claim submitted';
      var photoFailed = false;
      if (_photo != null) {
        try {
          await repo.attachClaimBill(id, bytes: _photo!.bytes, filename: _photo!.filename);
        } on ApiException catch (ex) {
          photoFailed = true;
          said = 'Claim submitted, but the photo was not attached: ${ex.displayMessage}';
        }
      }
      if (!mounted) return;
      Toast.show(context, said, tone: photoFailed ? Tone.warning : Tone.success);
      Navigator.pop(context, true);
    } on ApiException catch (ex) {
      if (mounted) setState(() => _errors = {...ex.fieldErrors, '_': ex.displayMessage});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('New claim', style: AppText.title),
        if (_errors['_'] != null) ...[const SizedBox(height: AppSpace.sm), Text(_errors['_']!, style: AppText.secondary.copyWith(color: AppColors.danger))],
        const SizedBox(height: AppSpace.lg),
        const FieldLabel('Category', required: true),
        ChoiceChips<String>(padding: EdgeInsets.zero, options: claimCategories, selected: _category, labelOf: statusLabel, onSelected: (c) => setState(() => _category = c)),
        const SizedBox(height: AppSpace.lg),
        DateField(label: 'Date of expense', required: true, value: _date, lastDate: DateTime.now(), onChanged: (d) => setState(() => _date = d!)),
        const SizedBox(height: AppSpace.lg),
        AppTextField(
          label: 'Amount',
          required: true,
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          prefixIcon: AppIcons.rupee,
          errorText: _errors['amount'],
        ),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'What was it for?', required: true, controller: _desc, maxLines: 3, minLines: 2, maxLength: 1000, errorText: _errors['description'], textCapitalization: TextCapitalization.sentences),
        const SizedBox(height: AppSpace.lg),
        AppTextField(label: 'Bill / receipt no.', controller: _bill, hint: 'Optional'),
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(
          label: _photo == null ? 'Add a photo of the bill' : 'Photo added. Change it',
          icon: _photo == null ? AppIcons.camera : AppIcons.check,
          expand: true,
          onPressed: () async {
            final p = await pickPhoto(context);
            if (p != null && mounted) setState(() => _photo = p);
          },
        ),
        const SizedBox(height: AppSpace.xl),
        AppButton(label: 'Submit claim', expand: true, loading: _busy, onPressed: _submit),
      ]),
    );
  }
}
