import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../../../shared/components/record_picker.dart';
import '../../../shared/forms/form_config.dart';
import '../../../shared/forms/form_fields.dart';
import '../../../shared/forms/form_model.dart';
import '../../../shared/forms/form_scaffold.dart';
import '../../ops/op_screens.dart';
import '../data/document_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

class _Line {
  _Line.of(Json item, Json? variant, {required bool sales})
      : itemId = item.str('id'),
        name = item.str('name'),
        code = variant?.str('sku') ?? item.str('itemCode'),
        variantSku = variant?.str('sku') ?? '',
        size = variant?.str('size') ?? '',
        color = variant?.str('color') ?? '',
        rate = item.money(sales ? 'sellingPrice' : 'purchasePrice'),
        taxRate = formatQty(item.number('taxRatePercent'));

  /// A line of a saved document, for editing or copying it.
  _Line.saved(Json l)
      : itemId = l.str('itemId'),
        name = l.str('itemName'),
        code = l.str('variantSku', l.str('itemCode')),
        variantSku = l.str('variantSku'),
        size = l.str('size'),
        color = l.str('color'),
        description = l.str('description'),
        unitName = l.str('unitName'),
        quantity = formatQty(l.number('quantity')),
        rate = l.money('rate'),
        discountPercent = formatQty(l.number('discountPercent')),
        taxRate = formatQty(l.number('taxRatePercent'));

  final String itemId;
  final String name;
  final String code;
  final String variantSku;
  final String size;
  final String color;
  String description = '';
  String unitName = '';
  String quantity = '1';
  String rate;
  String discountPercent = '0';
  String taxRate;

  String get variantLabel => [size, color].where((s) => s.isNotEmpty).join(' / ');

  Json toJson() => {
        'itemId': itemId,
        if (variantSku.isNotEmpty) 'variantSku': variantSku,
        if (size.isNotEmpty) 'size': size,
        if (color.isNotEmpty) 'color': color,
        if (description.isNotEmpty) 'description': description,
        if (unitName.isNotEmpty) 'unitName': unitName,
        'quantity': num.parse(quantity),
        'rate': Money.normalizeInput(rate),
        'discountPercent': num.parse(discountPercent.isEmpty ? '0' : discountPercent),
        'taxRatePercent': num.parse(taxRate.isEmpty ? '0' : taxRate),
      };
}

/// Creates a document as a draft, or edits one the workflow still lets be
/// edited. The server prices it (discounts, CGST/SGST or IGST, round-off);
/// the user reviews the computed totals on the detail screen.
class DocumentFormScreen extends ConsumerStatefulWidget {
  const DocumentFormScreen({super.key, required this.type, this.id, this.copyFrom});
  final DocType type;

  /// The document being edited.
  final String? id;

  /// A document to start a new one from.
  final String? copyFrom;

  @override
  ConsumerState<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends ConsumerState<DocumentFormScreen> {
  DocType get t => widget.type;
  bool get _editing => widget.id != null;

  FormModel? _head;
  FormModel? _tail;
  Object? _loadError;
  final _lines = <_Line>[];
  final _headKey = GlobalKey<FormSectionsState>();
  final _scroll = ScrollController();
  bool _linesChanged = false;
  String? _busy;
  String? _error;
  String? _linesError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _head?.dispose();
    _tail?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final api = ref.read(apiClientProvider);
    final source = widget.id ?? widget.copyFrom;
    try {
      final Json record;
      if (source != null) {
        final doc = await ref.read(documentRepositoryProvider).get(t, source);
        // A copy takes the party, items, shipping and notes, as on the web.
        record = {
          if (_editing) ...doc.j,
          t.partyIdField: doc.j[t.partyIdField],
          'notes': doc.j['notes'],
          'shippingCharge': doc.totals.shipping,
          if (!_editing) 'documentDate': Dates.api(DateTime.now()),
        };
        _lines
          ..clear()
          ..addAll(doc.j.list('lines').map(_Line.saved));
      } else {
        // Due date, validity, terms and notes from the workspace's settings.
        Json defaults = const {};
        try {
          defaults = await api.getJson('/api/settings/document-defaults', query: {'docType': t.key});
        } on ApiException {
          // Without them the form simply starts blank.
        }
        record = {...defaults, 'documentDate': Dates.api(DateTime.now())};
      }
      if (!mounted) return;
      final access = ref.read(accessProvider);
      final extras = [for (final f in FormCatalog.current.documents[t.key]?.extraFields ?? const <FieldConfig>[]) _typed(f)];
      bool isTail(FieldConfig f) => f.type == FieldType.textarea;
      setState(() {
        _head = FormModel(access: access, editing: _editing, record: record, sections: [
          SectionConfig('Details', [
            FieldConfig(t.partyIdField, t.partyLabel, FieldType.reference, required: true, reference: RefConfig(t.partyResource)),
            const FieldConfig('documentDate', 'Date', FieldType.date, required: true),
            ...extras.where((f) => !isTail(f)),
          ]),
        ]);
        _tail = FormModel(access: access, editing: _editing, record: record, sections: [
          SectionConfig('Charges & notes', [
            const FieldConfig('shippingCharge', 'Shipping charge', FieldType.money, defaultValue: '0'),
            ...extras.where(isTail),
            const FieldConfig('notes', 'Notes', FieldType.textarea),
          ]),
        ]);
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  /// The website types its date extras as text and draws a calendar by name.
  static FieldConfig _typed(FieldConfig f) => f.name.endsWith('Date') || f.name == 'validUntil' ? FieldConfig(f.name, f.label, FieldType.date, required: f.required, hint: f.hint) : f;

  bool get _dirty => _linesChanged || (_head?.dirty ?? false) || (_tail?.dirty ?? false);

  Future<void> _addLine() async {
    final item = await pickRecord(context, resource: 'items', title: 'Add item');
    if (item == null || !mounted) return;
    Json? variant;
    final variants = item.list('variants').where((v) => v.boolean('isActive', true)).toList();
    if (item.boolean('hasVariants') && variants.isNotEmpty) {
      variant = await showAppSheet<Json>(context, builder: (ctx) => _VariantSheet(item: item, variants: variants));
      if (variant == null) return;
    }
    final line = _Line.of(item, variant, sales: t.isSales);
    if (!mounted || !await _editLine(line)) return;
    setState(() {
      _lines.add(line);
      _linesError = null;
    });
  }

  Future<bool> _editLine(_Line line) async {
    final ok = await showAppSheet<bool>(context, builder: (ctx) => _LineSheet(line: line));
    if (ok == true && mounted) setState(() => _linesChanged = true);
    return ok == true;
  }

  Future<void> _save({bool submit = false}) async {
    FocusScope.of(context).unfocus();
    final head = _head!, tail = _tail!;
    final problems = head.validate(), tailProblems = tail.validate();
    head.showErrors(problems);
    tail.showErrors(tailProblems);
    setState(() {
      _error = null;
      _linesError = _lines.isEmpty ? 'Add at least one item' : null;
    });
    if (problems.isNotEmpty || tailProblems.isNotEmpty || _lines.isEmpty) {
      Toast.show(context, _lines.isEmpty && problems.isEmpty ? 'Add at least one item' : 'Some fields need attention');
      if (problems.isNotEmpty) _headKey.currentState?.revealFirstError();
      return;
    }

    final values = {...head.payload(), ...tail.payload()}..removeWhere((_, v) => v == '');
    final body = <String, dynamic>{'shippingCharge': '0', ...values, 'lines': [for (final l in _lines) l.toJson()]};
    final repo = ref.read(documentRepositoryProvider);
    setState(() => _busy = submit ? 'submit' : 'save');
    try {
      final doc = _editing ? await repo.update(t, widget.id!, body) : await repo.create(t, body);
      head.markSaved();
      tail.markSaved();
      _linesChanged = false;
      if (!mounted) return;
      if (_editing) {
        doc.approvalMessage == null ? Toast.success(context, '${t.label} saved') : Toast.held(context, doc.approvalMessage);
        context.pop(true);
        return;
      }
      // The draft exists from here on, whatever happens to the next step.
      var message = '${t.label} ${doc.number} saved as draft';
      var held = false;
      if (submit) {
        try {
          final next = (await repo.get(t, doc.id)).transitions.where((x) => x.to != 'CANCELLED').firstOrNull;
          if (next != null) {
            final said = await repo.transition(t, doc.id, next.to);
            held = (said ?? '').toLowerCase().contains('approval');
            message = said ?? message;
          }
        } on ApiException catch (e) {
          if (!mounted) return;
          Toast.show(context, '${doc.number} is saved as a draft. ${e.displayMessage}', tone: Tone.warning);
          context.pushReplacement('/docs/${t.key}/${doc.id}');
          return;
        }
      }
      if (!mounted) return;
      held ? Toast.held(context, message) : Toast.success(context, message);
      context.pushReplacement('/docs/${t.key}/${doc.id}');
    } on ApiException catch (e) {
      if (!mounted) return;
      head.showErrors(e.fieldErrors);
      tail.showErrors(e.fieldErrors);
      setState(() {
        _error = e.displayMessage;
        _linesError = e.fieldErrors.entries.where((x) => x.key == 'lines' || x.key.startsWith('lines.')).firstOrNull?.value;
      });
      Toast.error(context, e);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _editing ? 'Edit ${t.label.toLowerCase()}' : 'New ${t.label.toLowerCase()}';
    final access = ref.watch(accessProvider);
    if (!access.can(_editing ? t.editPermission : t.createPermission)) return NoAccessScreen(title: title);
    final head = _head, tail = _tail;
    if (head == null || tail == null) return Scaffold(appBar: AppTopBar(title: Text(title)), body: _loadError == null ? const SkeletonList() : ErrorState(error: _loadError!, onRetry: _load));
    final submitLabel = FormCatalog.current.documents[t.key]?.submitLabel;
    return UnsavedGuard(
      isDirty: () => _dirty,
      child: Scaffold(
        appBar: AppTopBar(title: Text(title)),
        body: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: IgnorePointer(
            ignoring: _busy != null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_error != null) ...[
                AppCard(color: AppColors.dangerBg, borderColor: AppColors.dangerLine, child: Text(_error!, style: AppText.secondary.copyWith(color: AppColors.danger))),
                const SizedBox(height: AppSpace.md),
              ],
              FormSections(key: _headKey, model: head),
              const SizedBox(height: AppSpace.md),
              _itemsCard(),
              const SizedBox(height: AppSpace.md),
              FormSections(model: tail),
              const SizedBox(height: AppSpace.md),
              const Row(children: [
                Icon(AppIcons.info, size: 16, color: AppColors.textTertiary),
                SizedBox(width: 6),
                Expanded(child: Text('Discounts, GST and totals are calculated by NEXORA when you save.', style: AppText.caption)),
              ]),
            ]),
          ),
        ),
        bottomNavigationBar: BottomActions(children: [
          if (_editing)
            AppButton(label: 'Save changes', expand: true, loading: _busy == 'save', onPressed: _busy == null ? _save : null)
          else ...[
            AppButton.secondary(label: 'Save draft', expand: true, loading: _busy == 'save', onPressed: _busy == null ? _save : null),
            if (submitLabel != null) AppButton(label: _short(submitLabel), expand: true, loading: _busy == 'submit', onPressed: _busy == null ? () => _save(submit: true) : null),
          ],
        ]),
      ),
    );
  }

  /// "Post immediately" → "Save & post": two buttons share a phone's width.
  static String _short(String label) => 'Save & ${label.split(' ').first.toLowerCase()}';

  Widget _itemsCard() => SectionCard(
        title: 'Items (${_lines.length})',
        trailing: TextButton.icon(onPressed: _addLine, icon: const Icon(AppIcons.add, size: 18), label: const Text('Add item')),
        children: [
          if (_lines.isEmpty || _linesError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
              child: Text(_linesError ?? 'No items yet.', style: AppText.secondary.copyWith(color: _linesError != null ? AppColors.danger : null)),
            ),
          for (var i = 0; i < _lines.length; i++) ...[
            if (i > 0) const Divider(),
            InkWell(
              onTap: () => _editLine(_lines[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_lines[i].name, style: AppText.bodyStrong),
                      Text([_lines[i].code, _lines[i].variantLabel].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                      const SizedBox(height: 4),
                      Text(
                        '${_lines[i].quantity} × ${Money.format(_lines[i].rate)}${_lines[i].discountPercent != '0' && _lines[i].discountPercent.isNotEmpty ? ' · ${_lines[i].discountPercent}% off' : ''} · GST ${_lines[i].taxRate}%',
                        style: AppText.secondary,
                      ),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(AppIcons.delete, size: 20),
                    onPressed: () => setState(() {
                      _lines.removeAt(i);
                      _linesChanged = true;
                    }),
                  ),
                ]),
              ),
            ),
          ],
        ],
      );
}

class _VariantSheet extends StatelessWidget {
  const _VariantSheet({required this.item, required this.variants});
  final Json item;
  final List<Json> variants;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Choose size / colour', style: AppText.title),
        Text(item.str('name'), style: AppText.secondary),
        const SizedBox(height: AppSpace.md),
        for (final v in variants)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text([v.str('size'), v.str('color')].where((s) => s.isNotEmpty).join(' / ').ifEmpty(v.str('sku'))),
            subtitle: Text(v.str('sku'), style: AppText.caption),
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () => Navigator.pop(context, v),
          ),
      ]),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _LineSheet extends StatefulWidget {
  const _LineSheet({required this.line});
  final _Line line;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  final _form = GlobalKey<FormState>();
  late final _qty = TextEditingController(text: widget.line.quantity);
  late final _rate = TextEditingController(text: widget.line.rate);
  late final _disc = TextEditingController(text: widget.line.discountPercent);
  late final _tax = TextEditingController(text: widget.line.taxRate);

  @override
  void dispose() {
    _qty.dispose();
    _rate.dispose();
    _disc.dispose();
    _tax.dispose();
    super.dispose();
  }

  String? _percent(String? v) {
    final n = num.tryParse((v ?? '').trim().isEmpty ? '0' : v!.trim());
    if (n == null || n < 0 || n > 100) return 'Between 0 and 100';
    return null;
  }

  void _done() {
    if (!(_form.currentState?.validate() ?? false)) return;
    widget.line
      ..quantity = _qty.text.trim()
      ..rate = Money.normalizeInput(_rate.text)
      ..discountPercent = _disc.text.trim().isEmpty ? '0' : _disc.text.trim()
      ..taxRate = _tax.text.trim().isEmpty ? '0' : _tax.text.trim();
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.line.name, style: AppText.title),
          Text([widget.line.code, if (widget.line.variantLabel.isNotEmpty) widget.line.variantLabel].join(' · '), style: AppText.secondary),
          const SizedBox(height: AppSpace.lg),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Quantity',
                required: true,
                controller: _qty,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: decimal,
                validator: (v) => (num.tryParse(v ?? '') ?? 0) > 0 ? null : 'More than 0',
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: AppTextField(
                label: 'Rate',
                required: true,
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: decimal,
                validator: (v) => Money.isValidInput(Money.normalizeInput(v ?? ''), allowZero: true) ? null : 'e.g. 499.00',
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.lg),
          Row(children: [
            Expanded(child: AppTextField(label: 'Discount %', controller: _disc, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: decimal, validator: _percent)),
            const SizedBox(width: AppSpace.md),
            Expanded(child: AppTextField(label: 'GST %', controller: _tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: decimal, validator: _percent)),
          ]),
          const SizedBox(height: AppSpace.xl),
          AppButton(label: 'Done', expand: true, onPressed: _done),
        ]),
      ),
    );
  }
}
