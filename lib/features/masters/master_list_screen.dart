import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/catalog.dart';
import '../../shared/components/new_button.dart';
import 'master_repository.dart';
import 'master_view.dart';
import '../../core/widgets/bars.dart';

/// Any master on the generic resource framework.
class MasterListScreen extends ConsumerStatefulWidget {
  const MasterListScreen({super.key, required this.type});
  final MasterType type;

  @override
  ConsumerState<MasterListScreen> createState() => _MasterListScreenState();
}

class _MasterListScreenState extends ConsumerState<MasterListScreen> {
  final _list = PagedListController();
  String _query = '';
  // "All" by default: not every master has a status field, and filtering on
  // one that doesn't exist would hide every record.
  String _status = '';

  /// Opens a screen and reloads if it changed anything.
  Future<void> _open(String route) async {
    if (await context.push<bool>(route) == true) _list.reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final canCreate = t.form != null && ref.watch(accessProvider).can(t.createPermission);
    final repo = ref.watch(masterRepositoryProvider);
    return Scaffold(
      appBar: AppTopBar(title: Text(t.title)),
      floatingActionButton: canCreate ? NewButton(label: 'New', onPressed: () => _open('/masters/${t.key}/new')) : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.sm),
          child: SearchField(hint: 'Search ${t.title.toLowerCase()}', onChanged: (q) => setState(() => _query = q)),
        ),
        ChoiceChips<String>(options: const ['', 'ACTIVE', 'INACTIVE'], selected: _status, labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s), onSelected: (s) => setState(() => _status = s)),
        Expanded(
          child: PagedListView<Json>(
            controller: _list,
            padding: NewButton.listPadding,
            queryKey: (_query, _status),
            fetch: (page) => repo.list(t.key, page: page, query: _query, status: _status),
            emptyIcon: t.icon,
            emptyTitle: 'No ${t.title.toLowerCase()}',
            emptyMessage: _query.isEmpty ? null : 'Nothing matches "$_query".',
            itemBuilder: (context, r) {
              final code = MasterLabels.code(r, t);
              final sub = MasterLabels.subtitle(r, t);
              final status = r.str('status');
              return MasterTitle(
                type: t,
                record: r,
                builder: (title) => ListRow(
                  onTap: () => _open('/masters/${t.key}/${r.str('id')}'),
                  leading: Avatar(title, size: 38),
                  title: title,
                  subtitle: [code, sub].where((s) => s.isNotEmpty && s != title).join(' · '),
                  trailingTop: t.moneyField == null ? null : Text(Money.format(r.money(t.moneyField!)), style: AppText.figureSmall),
                  trailingBottom: status.isEmpty || status == 'ACTIVE' ? null : StatusBadge(status, dense: true),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
