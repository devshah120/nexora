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
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/catalog.dart';
import 'payment_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

class PaymentDetailScreen extends ConsumerStatefulWidget {
  const PaymentDetailScreen({super.key, required this.type, required this.id});
  final PaymentType type;
  final String id;

  @override
  ConsumerState<PaymentDetailScreen> createState() => _PaymentDetailScreenState();
}

class _PaymentDetailScreenState extends ConsumerState<PaymentDetailScreen> {
  bool _changed = false;

  Future<void> _cancel(PaymentRecord p) async {
    final ok = await noteActionSheet(
      context,
      title: 'Cancel ${p.number}',
      message: 'The money it settled goes back onto the invoices it was allocated to, and the ledger entry is reversed.',
      actionLabel: 'Cancel ${widget.type.label.toLowerCase()}',
      fieldLabel: 'Reason',
      minLength: 3,
      destructive: true,
      onSubmit: (reason) async {
        final msg = await ref.read(paymentRepositoryProvider).cancel(widget.type, p.id, reason);
        if (mounted) Toast.success(context, msg ?? 'Cancelled');
      },
    );
    if (ok) {
      _changed = true;
      ref.invalidate(paymentProvider((widget.type, widget.id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final async = ref.watch(paymentProvider((t, widget.id)));
    final canCancel = ref.watch(accessProvider).can(t.cancelPermission);
    final invoiceType = t.key == 'receipts' ? 'sales-invoices' : 'purchase-invoices';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppTopBar(title: Text(async.value?.number ?? t.label)),
        body: AsyncView<PaymentRecord>(
          value: async,
          onRetry: () => ref.invalidate(paymentProvider((t, widget.id))),
          builder: (p) => ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
            children: [
              RecordHeader(
                title: p.partyName,
                subtitle: '${t.label} · ${p.number}',
                icon: t.icon,
                badge: StatusBadge(p.status),
                amount: Money.format(p.amount),
                amountLabel: t.key == 'receipts' ? 'Received' : 'Paid',
              ),
              const SizedBox(height: AppSpace.md),
              SectionCard(
                title: 'Details',
                children: [
                  KeyValueRow('Date', Dates.day(p.date)),
                  KeyValueRow(t.partyLabel, [p.partyName, if (p.partyCode.isNotEmpty) '(${p.partyCode})'].join(' ')),
                  KeyValueRow('Mode', statusLabel(p.mode)),
                  if (p.referenceNumber.isNotEmpty) KeyValueRow('Reference', p.referenceNumber),
                  if (p.referenceDate != null) KeyValueRow('Reference date', Dates.day(p.referenceDate)),
                  KeyValueRow('Allocated to invoices', Money.format(p.allocated)),
                  KeyValueRow('On account', Money.format(p.unallocated)),
                  if (p.cancellationReason.isNotEmpty) KeyValueRow('Cancellation reason', p.cancellationReason),
                ],
              ),
              if (p.allocations.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  title: 'Allocations',
                  children: [
                    for (final a in p.allocations)
                      InkWell(
                        onTap: () => context.push('/docs/$invoiceType/${a.str('invoiceId')}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                          child: Row(
                            children: [
                              const Icon(AppIcons.invoice, size: 18, color: AppColors.textTertiary),
                              const SizedBox(width: AppSpace.sm),
                              Expanded(child: Text(a.str('invoiceNumber'), style: AppText.body)),
                              Text(Money.format(a.money('amount')), style: AppText.figureSmall),
                              const Icon(AppIcons.chevronRight, size: 18, color: AppColors.textTertiary),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (p.notes.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  title: 'Notes',
                  children: [Text(p.notes, style: AppText.body)],
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: async.value?.status == 'CONFIRMED' && canCancel
            ? ActionBar(
                child: AppButton.secondary(label: 'Cancel ${t.label.toLowerCase()}', expand: true, onPressed: () => _cancel(async.value!)),
              )
            : null,
      ),
    );
  }
}
