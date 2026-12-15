import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/paged_list.dart';
import '../../features/masters/master_repository.dart';
import '../catalog.dart';
import '../../core/theme/app_icons.dart';

/// Searchable selector over any master (customers, vendors, items,
/// warehouses...). Returns the chosen record as the server sent it.
Future<Json?> pickRecord(BuildContext context, {required String resource, required String title, String status = 'ACTIVE'}) {
  return showModalBottomSheet<Json>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * 0.85,
      child: _Picker(resource: resource, title: title, status: status),
    ),
  );
}

class _Picker extends ConsumerStatefulWidget {
  const _Picker({required this.resource, required this.title, required this.status});
  final String resource;
  final String title;
  final String status;

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final type = Masters.byKey(widget.resource);
    final repo = ref.watch(masterRepositoryProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.md), child: Text(widget.title, style: AppText.title)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
          child: SearchField(autofocus: true, hint: 'Search by name or code', onChanged: (q) => setState(() => _q = q)),
        ),
        Expanded(
          child: PagedListView<Json>(
            queryKey: _q,
            separator: 0,
            showTotal: false,
            fetch: (page) => repo.list(widget.resource, page: page, query: _q, status: widget.status),
            emptyTitle: 'No matches',
            emptyMessage: 'Try another name or code.',
            itemBuilder: (context, r) {
              final code = MasterLabels.code(r, type);
              final sub = MasterLabels.subtitle(r, type);
              final money = type?.moneyField == null ? null : r.money(type!.moneyField!);
              return InkWell(
                onTap: () => Navigator.pop(context, r),
                borderRadius: AppRadius.control,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: AppSpace.xs),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(MasterLabels.title(r, type), style: AppText.bodyStrong),
                        if (code.isNotEmpty || sub.isNotEmpty) Text([code, sub].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                      ]),
                    ),
                    if (money != null) Text(Money.format(money), style: AppText.figureSmall),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// A form field that opens [pickRecord] and shows the selection.
class RecordPickerField extends StatelessWidget {
  const RecordPickerField({super.key, required this.label, required this.value, required this.onTap, this.required = false, this.errorText, this.icon = AppIcons.search, this.placeholder, this.helper, this.onClear, this.enabled = true});
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool required;
  final String? errorText;
  final IconData icon;
  final String? placeholder;
  final String? helper;

  /// Shows a clear button while something is chosen.
  final VoidCallback? onClear;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final has = value != null && value!.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(label, required: required),
      InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadius.control,
        child: InputDecorator(
          decoration: InputDecoration(
            enabled: enabled,
            errorText: errorText,
            errorMaxLines: 3,
            helperText: helper,
            helperStyle: AppText.caption,
            helperMaxLines: 3,
            suffixIcon: has && onClear != null && enabled ? IconButton(tooltip: 'Clear', icon: const Icon(AppIcons.close, size: 18), onPressed: onClear) : Icon(icon, size: 20),
          ),
          child: Text(has ? value! : (placeholder ?? 'Select'), style: AppText.body.copyWith(color: has ? AppColors.textPrimary : AppColors.textTertiary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ]);
  }
}
