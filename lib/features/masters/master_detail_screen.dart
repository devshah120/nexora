import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_scaffold.dart';
import 'master_repository.dart';
import 'master_view.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// Any master's record: its values laid out like its form, with edit, copy
/// and delete for those who have the right. Pops true when it changed.
class MasterDetailScreen extends ConsumerStatefulWidget {
  const MasterDetailScreen({super.key, required this.type, required this.id});
  final MasterType type;
  final String id;

  @override
  ConsumerState<MasterDetailScreen> createState() => _MasterDetailScreenState();
}

class _MasterDetailScreenState extends ConsumerState<MasterDetailScreen> {
  bool _changed = false;

  MasterType get t => widget.type;

  void _reload() => ref.invalidate(masterRecordProvider((t.key, widget.id)));

  Future<void> _edit() async {
    if (await context.push<bool>('/masters/${t.key}/${widget.id}/edit') != true) return;
    _changed = true;
    _reload();
  }

  Future<void> _copy() async {
    if (await context.push<bool>('/masters/${t.key}/new?copyFrom=${widget.id}') == true) _changed = true;
  }

  Future<void> _delete(String title) async {
    final ok = await confirmSheet(context, title: 'Delete $title?', message: 'It disappears from lists and pickers. Documents that already use it are not affected.', confirmLabel: 'Delete', destructive: true);
    if (!ok) return;
    try {
      final res = await ref.read(masterRepositoryProvider).delete(t.key, widget.id);
      if (!mounted) return;
      res.held ? Toast.held(context, res.message) : Toast.success(context, '${t.label} deleted');
      if (!res.held) context.pop(true);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(masterRecordProvider((t.key, widget.id)));
    final access = ref.watch(accessProvider);
    final record = async.value;
    final canEdit = record != null && t.form != null && access.can(t.editPermission);
    final canCopy = record != null && t.form != null && access.can(t.createPermission);
    final canDelete = record != null && access.can(t.deletePermission);
    final isEmployee = record != null && t.key == Masters.hrEmployees.key && access.can('hr-employee-directory.view');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppTopBar(title: Text(t.label), actions: [
          if (canCopy || canDelete || isEmployee)
            PopupMenuButton<VoidCallback>(
              tooltip: 'More',
              icon: const Icon(AppIcons.moreVert),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                if (isEmployee)
                  PopupMenuItem(
                    value: () async {
                      await context.push<void>('/hr/employees/${widget.id}');
                      _changed = true;
                      _reload();
                    },
                    child: const Text('History & login'),
                  ),
                if (canCopy) PopupMenuItem(value: _copy, child: const Text('Copy')),
                if (canDelete) PopupMenuItem(value: () => _delete(MasterLabels.title(record, t)), child: const Text('Delete', style: TextStyle(color: AppColors.danger))),
              ],
            ),
        ]),
        body: AsyncView<Json>(
          value: async,
          onRetry: _reload,
          builder: (r) {
            final status = r.str('status');
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
                children: [
                  MasterTitle(
                    type: t,
                    record: r,
                    builder: (title) => RecordHeader(
                      title: title,
                      subtitle: [MasterLabels.code(r, t), MasterLabels.subtitle(r, t)].where((s) => s.isNotEmpty && s != title).join(' · '),
                      icon: t.icon,
                      badge: status.isEmpty ? null : StatusBadge(status),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (t.form != null) MasterSections(type: t, record: r),
                  const SizedBox(height: AppSpace.md),
                  SectionCard(title: 'Record', children: [
                    KeyValueRow('Created', Dates.dayTime(r.date('createdAt'))),
                    KeyValueRow('Last updated', Dates.dayTime(r.date('updatedAt'))),
                  ]),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: canEdit ? BottomActions(children: [AppButton(label: 'Edit', icon: AppIcons.edit, expand: true, onPressed: _edit)]) : null,
      ),
    );
  }
}
