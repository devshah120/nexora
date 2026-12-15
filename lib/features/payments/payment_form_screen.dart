import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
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
import '../../shared/catalog.dart';
// statusLabel (mode chips) comes from status_badge.dart.
import '../../shared/components/date_field.dart';
import '../../shared/components/record_picker.dart';
import 'payment_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// Records a receipt or payment and (optionally) allocates it to the party's
/// open invoices. Amounts are typed as decimal strings and sent as-is; the
/// server validates the allocation against what is actually due and keeps
/// any remainder on account.
class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({super.key, required this.type});
  final PaymentType type;

  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> {
  Json? _party;
  DateTime _date = DateTime.now();
  String _mode = 'BANK';
  final _amount = TextEditingController();
  final _ref = TextEditingController();
  final _notes = TextEditingController();
  List<OpenInvoice>? _open;
  Object? _openError;
  final Map<String, TextEditingController> _alloc = {};
  bool _saving = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _amount.dispose();
    _ref.dispose();
    _notes.dispose();
    for (final c in _alloc.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickParty() async {
    final r = await pickRecord(context, resource: widget.type.partyResource, title: 'Choose ${widget.type.partyLabel.toLowerCase()}');
    if (r == null) return;
    setState(() {
      _party = r;
      _open = null;
      _openError = null;
      for (final c in _alloc.values) {
        c.dispose();
      }
      _alloc.clear();
    });
    try {
      final list = await ref.read(paymentRepositoryProvider).outstanding(widget.type, r.str('id'));
      if (mounted) setState(() => _open = list);
    } catch (e) {
      if (mounted) setState(() => _openError = e);
    }
  }

  TextEditingController _ctrl(String id) => _alloc.putIfAbsent(id, TextEditingController.new);

  Future<void> _save() async {
    final errors = <String, String>{};
    final amount = Money.normalizeInput(_amount.text);
    if (_party == null) errors['partyId'] = 'Choose a ${widget.type.partyLabel.toLowerCase()}';
    if (!Money.isValidInput(amount)) errors['amount'] = 'Enter an amount like 1500 or 1500.50';
    final allocations = <Map<String, String>>[];
    for (final e in _alloc.entries) {
      final v = Money.normalizeInput(e.value.text);
      if (v.isEmpty || Money.isZero(v)) continue;
      if (!Money.isValidInput(v)) {
        errors['alloc.${e.key}'] = 'Invalid amount';
        continue;
      }
      allocations.add({'invoiceId': e.key, 'amount': v});
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    setState(() => _saving = true);
    try {
      final res = await ref.read(paymentRepositoryProvider).create(widget.type, {
        'partyId': _party!.str('id'),
        'documentDate': Dates.api(_date),
        'amount': amount,
        'mode': _mode,
        if (_ref.text.trim().isNotEmpty) 'referenceNumber': _ref.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        'allocations': allocations,
      });
      if (!mounted) return;
      res.held ? Toast.held(context, res.message) : Toast.success(context, res.message ?? '${widget.type.label} recorded');
      context.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {...e.fieldErrors, '_': e.displayMessage});
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Scaffold(
      appBar: AppTopBar(title: Text('Record ${t.label.toLowerCase()}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (_errors['_'] != null) ...[
            AppCard(
              color: AppColors.dangerBg,
              borderColor: AppColors.dangerLine,
              child: Text(_errors['_']!, style: AppText.secondary.copyWith(color: AppColors.danger)),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          SectionCard(
            title: 'Details',
            children: [
              const SizedBox(height: AppSpace.xs),
              RecordPickerField(label: t.partyLabel, required: true, value: _party?.str('name'), errorText: _errors['partyId'], onTap: _pickParty),
              const SizedBox(height: AppSpace.lg),
              DateField(label: 'Date', required: true, value: _date, lastDate: DateTime.now().add(const Duration(days: 1)), onChanged: (d) => setState(() => _date = d!)),
              const SizedBox(height: AppSpace.lg),
              AppTextField(
                label: 'Amount',
                required: true,
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: decimal,
                prefixIcon: AppIcons.rupee,
                errorText: _errors['amount'],
              ),
              const SizedBox(height: AppSpace.lg),
              const FieldLabel('Mode', required: true),
              ChoiceChips<String>(padding: EdgeInsets.zero, options: paymentModes, selected: _mode, labelOf: statusLabel, onSelected: (m) => setState(() => _mode = m)),
              const SizedBox(height: AppSpace.lg),
              AppTextField(label: 'Reference no.', controller: _ref, hint: 'UTR, cheque or transaction ID'),
              const SizedBox(height: AppSpace.lg),
              AppTextField(label: 'Notes', controller: _notes, maxLines: 3, minLines: 2, textCapitalization: TextCapitalization.sentences),
              const SizedBox(height: AppSpace.sm),
            ],
          ),
          if (_party != null) ...[
            const SizedBox(height: AppSpace.md),
            SectionCard(
              title: 'Allocate to open invoices',
              children: [
                if (_openError != null)
                  ErrorState(error: _openError!, compact: true)
                else if (_open == null)
                  const Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                  )
                else if (_open!.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Text('No open invoices. The full amount stays on account.', style: AppText.secondary),
                  )
                else ...[
                  const Text('Leave blank to keep the amount on account.', style: AppText.caption),
                  for (final inv in _open!)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.md),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(inv.number, style: AppText.bodyStrong),
                                Text('Due ${Money.format(inv.due)} of ${Money.format(inv.grandTotal)}${inv.dueDate != null ? ' · by ${Dates.dayShort(inv.dueDate)}' : ''}', style: AppText.caption),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _ctrl(inv.id),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: decimal,
                              textAlign: TextAlign.right,
                              style: AppText.body,
                              decoration: InputDecoration(hintText: '0.00', errorText: _errors['alloc.${inv.id}']),
                            ),
                          ),
                          IconButton(tooltip: 'Allocate the full due', icon: const Icon(AppIcons.checkAll, size: 18), onPressed: () => setState(() => _ctrl(inv.id).text = inv.due)),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpace.md),
                  const Text('NEXORA checks each allocation against what is still due when you save.', style: AppText.caption),
                ],
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: ActionBar(
        child: AppButton(label: 'Save ${t.label.toLowerCase()}', expand: true, loading: _saving, onPressed: _save),
      ),
    );
  }
}
