import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../data/document_models.dart';
import '../data/document_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Any sales or purchase document list. Drill-through filters from the
/// dashboard (`outstanding=true`, `pendingInvoice=true`, date range) arrive
/// in [initialQuery] and show as a removable chip.
class DocumentListScreen extends ConsumerStatefulWidget {
  const DocumentListScreen({super.key, required this.type, this.initialQuery = const {}});
  final DocType type;
  final Map<String, String> initialQuery;

  @override
  ConsumerState<DocumentListScreen> createState() => _DocumentListScreenState();
}

class _DocumentListScreenState extends ConsumerState<DocumentListScreen> {
  String _query = '';
  String _status = '';
  late Map<String, String> _extra = {
    for (final e in widget.initialQuery.entries)
      if (const {'outstanding', 'pendingInvoice', 'pendingDelivery', 'fromDate', 'toDate', 'paymentStatus', 'statusIn', 'minAgeDays', 'maxAgeDays'}.contains(e.key)) e.key: e.value,
  };
  final _list = PagedListController();

  String get _extraLabel {
    final parts = <String>[
      if (_extra['outstanding'] == 'true') 'Outstanding',
      if (_extra['pendingInvoice'] == 'true') 'Not fully invoiced',
      if (_extra['pendingDelivery'] == 'true') 'Not fully delivered',
      if (_extra['paymentStatus'] != null) statusLabel(_extra['paymentStatus']!),
      if (_extra['fromDate'] != null || _extra['toDate'] != null) '${Dates.dayKeyLabel(_extra['fromDate'])} – ${Dates.dayKeyLabel(_extra['toDate'])}',
    ];
    return parts.join(' · ');
  }

  Future<void> _open(DocumentRecord d) async {
    final changed = await context.push<bool>('/docs/${widget.type.key}/${d.id}');
    if (changed == true) _list.reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final access = ref.watch(accessProvider);
    final repo = ref.watch(documentRepositoryProvider);
    final statuses = ['', ...?DocTypes.statuses[t.key]];

    return Scaffold(
      appBar: AppTopBar(title: Text(t.title)),
      floatingActionButton: access.can(t.createPermission)
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await context.push<bool>('/docs/${t.key}/new');
                if (created == true) _list.reload();
              },
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              icon: const Icon(AppIcons.add),
              label: Text('New ${t.label.toLowerCase()}'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.sm),
          child: SearchField(hint: 'Number or ${t.partyLabel.toLowerCase()}', onChanged: (q) => setState(() => _query = q)),
        ),
        ChoiceChips<String>(options: statuses, selected: _status, labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s), onSelected: (s) => setState(() => _status = s)),
        if (_extra.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(_extraLabel.isEmpty ? 'Filtered' : _extraLabel),
                onDeleted: () => setState(() => _extra = {}),
                deleteIcon: const Icon(AppIcons.close, size: 16),
                backgroundColor: AppColors.primarySoft,
                labelStyle: AppText.label.copyWith(color: AppColors.primary),
                side: const BorderSide(color: AppColors.primaryBorder),
              ),
            ),
          ),
        Expanded(
          child: PagedListView<DocumentRecord>(
            controller: _list,
            queryKey: (_query, _status, _extra.toString()),
            fetch: (page) => repo.list(t, page: page, query: _query, status: _status, extra: _extra),
            emptyIcon: t.icon,
            emptyTitle: 'No ${t.title.toLowerCase()}',
            emptyMessage: _query.isEmpty && _status.isEmpty && _extra.isEmpty ? null : 'Nothing matches these filters.',
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96),
            itemBuilder: (context, d) => DocumentRow(doc: d, type: t, onTap: () => _open(d)),
          ),
        ),
      ]),
    );
  }
}

class DocumentRow extends StatelessWidget {
  const DocumentRow({super.key, required this.doc, required this.type, required this.onTap});
  final DocumentRecord doc;
  final DocType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showPayment = doc.paymentStatus.isNotEmpty && doc.status != 'DRAFT' && doc.status != 'CANCELLED';
    return ListRow(
      onTap: onTap,
      leading: doc.partyName.isEmpty ? IconTile.neutral(type.icon, size: 38) : Avatar(doc.partyName, size: 38),
      title: doc.partyName.isEmpty ? doc.number : doc.partyName,
      subtitle: '${doc.number} · ${Dates.day(doc.date)}',
      meta: showPayment && doc.dueAmount != null && !Money.isZero(doc.dueAmount) ? 'Due ${Money.format(doc.dueAmount)}' : null,
      trailingTop: Text(Money.format(doc.grandTotal), style: AppText.figureSmall),
      trailingBottom: StatusBadge(showPayment ? doc.paymentStatus : doc.status, dense: true),
    );
  }
}
