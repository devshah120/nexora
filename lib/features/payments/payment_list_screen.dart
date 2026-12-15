import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/catalog.dart';
import 'payment_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

class PaymentListScreen extends ConsumerStatefulWidget {
  const PaymentListScreen({super.key, required this.type, this.initialQuery = const {}});
  final PaymentType type;
  final Map<String, String> initialQuery;

  @override
  ConsumerState<PaymentListScreen> createState() => _PaymentListScreenState();
}

class _PaymentListScreenState extends ConsumerState<PaymentListScreen> {
  String _query = '';
  String _mode = '';
  late Map<String, String> _extra = {
    for (final e in widget.initialQuery.entries)
      if (e.key == 'fromDate' || e.key == 'toDate') e.key: e.value,
  };
  final _list = PagedListController();

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final access = ref.watch(accessProvider);
    final repo = ref.watch(paymentRepositoryProvider);
    return Scaffold(
      appBar: AppTopBar(title: Text(t.title)),
      floatingActionButton: access.can(t.createPermission)
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await context.push<bool>('/pay/${t.key}/new');
                if (created == true) _list.reload();
              },
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              icon: const Icon(AppIcons.add),
              label: Text('Record ${t.label.toLowerCase()}'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.sm),
            child: SearchField(hint: 'Number or ${t.partyLabel.toLowerCase()}', onChanged: (q) => setState(() => _query = q)),
          ),
          ChoiceChips<String>(options: ['', ...paymentModes], selected: _mode, labelOf: (m) => m.isEmpty ? 'All modes' : statusLabel(m), onSelected: (m) => setState(() => _mode = m)),
          if (_extra.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text('${Dates.dayKeyLabel(_extra['fromDate'])} – ${Dates.dayKeyLabel(_extra['toDate'])}'),
                  onDeleted: () => setState(() => _extra = {}),
                  backgroundColor: AppColors.primarySoft,
                  side: const BorderSide(color: AppColors.primaryBorder),
                ),
              ),
            ),
          Expanded(
            child: PagedListView<PaymentRecord>(
              controller: _list,
              queryKey: (_query, _mode, _extra.toString()),
              fetch: (page) => repo.list(t, page: page, query: _query, mode: _mode, extra: _extra),
              emptyIcon: t.icon,
              emptyTitle: 'No ${t.title.toLowerCase()}',
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96),
              itemBuilder: (context, p) => ListRow(
                onTap: () async {
                  final changed = await context.push<bool>('/pay/${t.key}/${p.id}');
                  if (changed == true) _list.reload();
                },
                leading: IconTile(t.icon, size: 38, color: t.key == 'receipts' ? AppColors.success : AppColors.info, background: t.key == 'receipts' ? AppColors.successBg : AppColors.infoBg),
                title: p.partyName,
                subtitle: '${p.number} · ${Dates.day(p.date)} · ${statusLabel(p.mode)}',
                trailingTop: Text(Money.format(p.amount), style: AppText.figureSmall),
                trailingBottom: p.status == 'CONFIRMED' ? null : StatusBadge(p.status, dense: true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
