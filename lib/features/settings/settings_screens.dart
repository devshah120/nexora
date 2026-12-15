import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../shared/forms/form_config.dart';
import '../../shared/forms/form_model.dart';
import '../../shared/forms/form_scaffold.dart';
import '../../shared/forms/form_sheet.dart';
import '../ops/op_screens.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// One settings form: loads [path], shows [sections], saves with PUT.
class _SettingsFormScreen extends ConsumerStatefulWidget {
  const _SettingsFormScreen({required this.title, required this.path, required this.sections, required this.canEdit, this.description});
  final String title;
  final String? description;
  final String path;
  final List<SectionConfig> sections;
  final bool canEdit;

  @override
  ConsumerState<_SettingsFormScreen> createState() => _SettingsFormScreenState();
}

class _SettingsFormScreenState extends ConsumerState<_SettingsFormScreen> {
  FormModel? _model;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _model?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final record = await ref.read(apiClientProvider).getJson(widget.path);
      if (mounted) setState(() => _model = FormModel(sections: widget.sections, access: ref.read(accessProvider), editing: true, record: record));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save() async {
    final res = await ref.read(apiClientProvider).put(widget.path, body: _model!.payload());
    if (!mounted) return;
    _model!.markSaved();
    announce(context, res, 'Settings saved');
  }

  @override
  Widget build(BuildContext context) {
    if (_model == null) {
      return Scaffold(appBar: AppTopBar(title: Text(widget.title)), body: _error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load));
    }
    return FormScaffold(
      title: widget.title,
      submitLabel: 'Save settings',
      model: _model!,
      readOnly: !widget.canEdit,
      header: widget.description == null || widget.description!.isEmpty ? null : Text(widget.description!, style: AppText.secondary),
      onSubmit: _save,
    );
  }
}

/// A settings section of the website (items, sales, payroll, PF …).
class SettingsSectionScreen extends ConsumerWidget {
  const SettingsSectionScreen({super.key, required this.form});
  final SettingsForm form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    if (!access.canAny([form.viewPermission, form.editPermission])) return NoAccessScreen(title: form.title);
    return _SettingsFormScreen(title: form.title, description: form.description, path: '/api/settings/${form.key}', sections: form.sections, canEdit: access.can(form.editPermission));
  }
}

/// GST states and union territories (src/lib/gst/states.ts): place of supply
/// is decided by these names.
const gstStates = [
  'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chandigarh', 'Chhattisgarh', 'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Goa', 'Gujarat', 'Haryana',
  'Himachal Pradesh', 'Jammu and Kashmir', 'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Lakshadweep', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha',
  'Puducherry', 'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand', 'West Bengal', //
];

class BusinessProfileScreen extends ConsumerWidget {
  const BusinessProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    if (!access.canAny(const ['settings.view', 'settings.edit'])) return const NoAccessScreen(title: 'Business Profile');
    return _SettingsFormScreen(
      title: 'Business Profile',
      description: 'Printed on every invoice, and used to decide between CGST + SGST and IGST.',
      path: '/api/business',
      canEdit: access.can('settings.edit'),
      sections: [
        const SectionConfig('Business', [
          FieldConfig('tradeName', 'Business name', FieldType.text, required: true, minLength: 2),
          FieldConfig('legalName', 'Legal name', FieldType.text, required: true, minLength: 2),
          FieldConfig('gstin', 'GSTIN', FieldType.text, sendBlank: true, minLength: 15, hint: 'With a GSTIN, the state follows its first two digits.'),
          FieldConfig('currency', 'Currency', FieldType.text, required: true, minLength: 3),
        ]),
        SectionConfig('Contact', [
          const FieldConfig('email', 'Email', FieldType.email, required: true),
          const FieldConfig('phone', 'Phone', FieldType.tel, sendBlank: true, minLength: 7),
          const FieldConfig('address', 'Address', FieldType.textarea, sendBlank: true),
          const FieldConfig('city', 'City', FieldType.text, sendBlank: true),
          FieldConfig('state', 'State', FieldType.select, sendBlank: true, options: [for (final s in gstStates) FieldOption(s, s)]),
        ]),
      ],
    );
  }
}

/// Prefix and length of every document number.
class NumberingScreen extends ConsumerStatefulWidget {
  const NumberingScreen({super.key});

  @override
  ConsumerState<NumberingScreen> createState() => _NumberingScreenState();
}

class _NumberingScreenState extends ConsumerState<NumberingScreen> {
  Json? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await ref.read(apiClientProvider).getJson('/api/document-prefixes');
      if (mounted) setState(() => _data = j);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  static String example(Json s, String? year) {
    final n = '${s.integer('issued') + 1}'.padLeft(s.integer('padding', 6), '0');
    return [s.str('prefix'), ?year, n].join('-');
  }

  Future<void> _edit(Json s) async {
    final done = await showFormSheet<bool>(
      context,
      title: s.str('label'),
      message: '${s.integer('issued')} issued this year. Numbers already given out do not change.',
      submitLabel: 'Save',
      record: {'prefix': s['prefix'], 'padding': s['padding']},
      fields: const [
        FieldConfig('prefix', 'Prefix', FieldType.text, required: true, hint: '1 to 8 letters or digits. Each document needs its own.'),
        FieldConfig('padding', 'Digits in the number', FieldType.number, required: true, hint: '3 to 10'),
      ],
      onSubmit: (v) async {
        await ref.read(apiClientProvider).put('/api/document-prefixes', body: {
          'items': [{...v, 'documentType': s.str('documentType')}],
        });
        return true;
      },
    );
    if (done != true || !mounted) return;
    Toast.success(context, 'Numbering saved');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    const title = 'Numbering Series';
    if (!access.can('document-prefixes.view')) return const NoAccessScreen(title: title);
    final data = _data;
    if (data == null) return Scaffold(appBar: const AppTopBar(title: Text(title)), body: _error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load));
    final groups = <String, List<Json>>{};
    for (final s in data.list('items')) {
      groups.putIfAbsent(s.str('group', 'Other'), () => []).add(s);
    }
    final canEdit = access.can('document-prefixes.edit');
    return Scaffold(
      appBar: const AppTopBar(title: Text(title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: AppSpace.xxl), children: [
          for (final g in groups.entries) ...[
            SectionHeader(g.key),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final s in g.value)
                    ListTile(
                      title: Text(s.str('label'), style: AppText.body),
                      subtitle: Text('Next: ${example(s, data.strOrNull('financialYear'))}', style: AppText.caption),
                      trailing: canEdit ? const Icon(AppIcons.edit, size: 18, color: AppColors.textTertiary) : null,
                      onTap: canEdit ? () => _edit(s) : null,
                    ),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Shifts for employees or contractors, and holiday calendars for employees:
/// tick people, then choose what they follow.
class AssignScreen extends ConsumerStatefulWidget {
  const AssignScreen({super.key, required this.kind});
  final AssignKind kind;

  @override
  ConsumerState<AssignScreen> createState() => _AssignScreenState();
}

enum AssignKind {
  shiftEmployees('Assign Shift to Employees', '/api/hr/shifts/assign/employees', 'hr-shift-assign-employees', 'shifts', 'shiftId', 'ids', 'shift', 'No shift of their own'),
  shiftContractors('Assign Shift to Contractors', '/api/hr/shifts/assign/contractors', 'hr-shift-assign-contractors', 'shifts', 'shiftId', 'ids', 'shift', 'No shift of their own'),
  holidays('Assign Holiday Calendar', '/api/hr/holidays/assign', 'hr-holiday-assign', 'calendars', 'calendarId', 'employeeIds', 'calendar', 'No calendar of their own');

  const AssignKind(this.title, this.path, this.module, this.choices, this.field, this.idsKey, this.filter, this.noneLabel);
  final String title;
  final String path;
  final String module;

  /// Response key of the choices, body keys of the choice and the people,
  /// query key of the filter.
  final String choices;
  final String field;
  final String idsKey;
  final String filter;
  final String noneLabel;
}

class _AssignScreenState extends ConsumerState<AssignScreen> {
  Json? _data;
  Object? _error;
  String _query = '';
  String _filter = '';
  final _picked = <String>{};
  int _generation = 0;

  AssignKind get k => widget.kind;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    try {
      final j = await ref.read(apiClientProvider).getJson(k.path, query: {'pageSize': 200, 'query': _query, k.filter: _filter});
      if (mounted && gen == _generation) {
        setState(() {
          _data = j;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && gen == _generation) setState(() => _error = e);
    }
  }

  List<Json> get _choices => _data!.list(k.choices);

  String _label(Json c) => [c.str('name'), if (c.str('startTime').isNotEmpty) '${c.str('startTime')}–${c.str('endTime')}', if (c.boolean('isDefault')) 'default'].join(' · ');

  Future<void> _assign() async {
    // "default" stands for none of their own; a blank choice cannot be picked.
    const none = 'default';
    final done = await showFormSheet<bool>(
      context,
      title: 'Assign to ${_picked.length}',
      submitLabel: 'Assign',
      fields: [
        FieldConfig('choice', k == AssignKind.holidays ? 'Holiday calendar' : 'Shift', FieldType.select, required: true, options: [
          for (final c in _choices) if (c.boolean('active')) FieldOption(c.str('id'), _label(c)),
          FieldOption(none, '${k.noneLabel} (follow the default)'),
        ]),
      ],
      onSubmit: (v) async {
        final res = await ref.read(apiClientProvider).put(k.path, body: {k.idsKey: _picked.toList(), k.field: v['choice'] == none ? null : v['choice']});
        if (mounted) announce(context, res, 'Assigned');
        return true;
      },
    );
    if (done != true || !mounted) return;
    setState(_picked.clear);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    if (!access.can('${k.module}.view')) return NoAccessScreen(title: k.title);
    final canEdit = access.can('${k.module}.edit');
    final data = _data;
    if (data == null) return Scaffold(appBar: AppTopBar(title: Text(k.title)), body: _error == null ? const SkeletonList() : ErrorState(error: _error!, onRetry: _load));
    final items = data.list('items');
    final names = {for (final c in _choices) c.str('id'): _label(c)};
    final all = items.isNotEmpty && items.every((r) => _picked.contains(r.str('id')));
    return Scaffold(
      appBar: AppTopBar(title: Text(k.title), actions: [
        if (canEdit && items.isNotEmpty)
          TextButton(
            onPressed: () => setState(() => all ? _picked.clear() : _picked.addAll([for (final r in items) r.str('id')])),
            child: Text(all ? 'Clear' : 'Select all'),
          ),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, 0),
          child: SearchField(
            hint: 'Search name, code or location',
            onChanged: (q) {
              _query = q;
              _load();
            },
          ),
        ),
        ChoiceChips<String>(
          options: ['', 'none', ...names.keys],
          selected: _filter,
          labelOf: (id) => id.isEmpty ? 'Everyone' : (id == 'none' ? k.noneLabel : names[id]!.split(' · ').first),
          onSelected: (id) {
            setState(() => _filter = id);
            _load();
          },
        ),
        if (data.integer('total') > items.length)
          Padding(padding: const EdgeInsets.all(AppSpace.sm), child: Text('Showing the first ${items.length} of ${data.integer('total')}. Search to narrow the list.', style: AppText.caption)),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(title: 'Nobody here', icon: AppIcons.personSearch)
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final r = items[i], id = r.str('id');
                    final own = r.strOrNull(k.field);
                    final detail = [r.str('code', r.str('employeeCode')), r.str('detail', r.str('department')), r.str('location')].where((s) => s.isNotEmpty).join(' · ');
                    return CheckboxListTile(
                      value: _picked.contains(id),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(r.str('name'), style: AppText.bodyStrong),
                      subtitle: Text('$detail\n${own == null ? 'Follows the default' : names[own] ?? 'Removed'}', style: AppText.caption),
                      isThreeLine: true,
                      onChanged: !canEdit ? null : (v) => setState(() => v == true ? _picked.add(id) : _picked.remove(id)),
                    );
                  },
                ),
        ),
      ]),
      bottomNavigationBar: _picked.isEmpty ? null : BottomActions(children: [AppButton(label: 'Assign to ${_picked.length}', expand: true, onPressed: _assign)]),
    );
  }
}
