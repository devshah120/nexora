import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/paged.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

final _posOrderProvider = FutureProvider.autoDispose.family<Json, String>((ref, id) => ref.watch(apiClientProvider).getJson('/api/pos/orders/$id'));

enum _Range { today, week, all }

/// Counter bills (`GET /api/pos/orders`): today's bills by default.
class PosBillsScreen extends ConsumerStatefulWidget {
  const PosBillsScreen({super.key});

  @override
  ConsumerState<PosBillsScreen> createState() => _PosBillsScreenState();
}

class _PosBillsScreenState extends ConsumerState<PosBillsScreen> {
  _Range _range = _Range.today;

  Map<String, dynamic> get _dates {
    final now = DateTime.now();
    return switch (_range) {
      _Range.today => {'fromDate': Dates.api(now), 'toDate': Dates.api(now)},
      _Range.week => {'fromDate': Dates.api(now.subtract(const Duration(days: 6))), 'toDate': Dates.api(now)},
      _Range.all => <String, dynamic>{},
    };
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(apiClientProvider);
    return Scaffold(
      appBar: const AppTopBar(title: Text('Counter bills')),
      body: Column(children: [
        ChoiceChips<_Range>(
          options: _Range.values,
          selected: _range,
          labelOf: (r) => switch (r) { _Range.today => "Today's bills", _Range.week => 'Last 7 days', _Range.all => 'All' },
          onSelected: (r) => setState(() => _range = r),
        ),
        Expanded(
          child: PagedListView<Json>(
            queryKey: _range,
            fetch: (page) async => Paged.fromJson(await api.getJson('/api/pos/orders', query: {..._dates, 'page': page, 'pageSize': 20}), (x) => x),
            emptyIcon: AppIcons.receipt,
            emptyTitle: 'No bills',
            emptyMessage: 'Counter sales show here as they are billed.',
            itemBuilder: (context, o) {
              final total = o.obj('totals').money('grandTotal');
              final customer = o.str('customerName');
              return ListRow(
                onTap: () => showAppSheet<void>(context, builder: (_) => _BillSheet(id: o.str('id'))),
                leading: const IconTile.neutral(AppIcons.receipt, size: 38),
                title: o.str('orderNumber'),
                subtitle: [Dates.dayTime(o.date('createdAt')), if (customer.isNotEmpty) customer, if (o.str('cashierName').isNotEmpty) o.str('cashierName')].join(' · '),
                trailingTop: Text(Money.format(total), style: AppText.figureSmall),
                trailingBottom: o.str('status').isEmpty ? null : StatusBadge(o.str('status'), dense: true),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _BillSheet extends ConsumerWidget {
  const _BillSheet({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_posOrderProvider(id));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: AsyncView<Json>(
        value: async,
        loading: const Padding(padding: EdgeInsets.all(AppSpace.xxl), child: Center(child: CircularProgressIndicator())),
        builder: (o) {
          final totals = o.obj('totals');
          final payments = o.list('payments');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(o.str('orderNumber', o.str('documentNumber')), style: AppText.title),
            Text(Dates.dayTime(o.date('createdAt')), style: AppText.secondary),
            const SizedBox(height: AppSpace.lg),
            for (final l in o.list('lines'))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text('${l.str('itemName')} × ${formatQty(l.number('quantity'))}', style: AppText.body)),
                  Text(Money.format(l.money('lineTotal')), style: AppText.figureSmall),
                ]),
              ),
            const Divider(height: AppSpace.xl),
            if (totals.isNotEmpty) ...[
              KeyValueRow('Taxable', Money.format(totals.money('taxableAmount'))),
              KeyValueRow('GST', Money.format(totals.money('totalTax'))),
              if (!Money.isZero(totals.money('discountAmount'))) KeyValueRow('Discount', Money.format(totals.money('discountAmount'))),
              if (!Money.isZero(totals.money('couponDiscount'))) KeyValueRow('Coupon', Money.format(totals.money('couponDiscount'))),
              if (!Money.isZero(totals.money('roundOff'))) KeyValueRow('Round off', Money.format(totals.money('roundOff'))),
              KeyValueRow('Total', Money.format(totals.money('grandTotal')), emphasize: true),
            ],
            if (payments.isNotEmpty) ...[
              const SizedBox(height: AppSpace.md),
              const Text('PAID BY', style: AppText.overline),
              for (final p in payments) KeyValueRow(statusLabel(p.str('mode')), Money.format(p.money('amount'))),
            ],
          ]);
        },
      ),
    );
  }
}
