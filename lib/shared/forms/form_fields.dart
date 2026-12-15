import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../components/date_field.dart';
import '../components/month_field.dart';
import '../components/record_picker.dart';
import 'form_config.dart';
import 'form_model.dart';
import 'list_fields.dart';
import 'lookups.dart';
import '../../core/theme/app_icons.dart';

/// Draws a [FormModel]'s sections as cards of fields.
class FormSections extends StatefulWidget {
  const FormSections({super.key, required this.model, this.recordId, this.cards = true});
  final FormModel model;

  /// The record being edited (its stored photo is shown).
  final String? recordId;

  /// False inside a bottom sheet, where cards would nest.
  final bool cards;

  @override
  State<FormSections> createState() => FormSectionsState();
}

class FormSectionsState extends State<FormSections> {
  final _keys = <String, GlobalKey>{};

  /// Scrolls to the first field with a problem.
  void revealFirstError() {
    final errors = widget.model.errors;
    for (final f in widget.model.fields) {
      if (!errors.keys.any((k) => k == f.name || k.startsWith('${f.name}.'))) continue;
      final ctx = _keys[f.name]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.2, duration: AppMotion.of(ctx, AppMotion.base));
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final m = widget.model;
        final blocks = <Widget>[];
        for (final s in m.sections) {
          final fields = s.fields.where(m.shown).toList();
          if (fields.isEmpty) continue;
          final children = <Widget>[
            if (s.description != null) Padding(padding: const EdgeInsets.only(bottom: AppSpace.md), child: Text(s.description!, style: AppText.caption)),
            for (var i = 0; i < fields.length; i++)
              Padding(
                key: _keys.putIfAbsent(fields[i].name, GlobalKey.new),
                padding: EdgeInsets.only(top: i == 0 ? AppSpace.xs : AppSpace.lg),
                child: _FieldInput(field: fields[i], model: m, recordId: widget.recordId),
              ),
            const SizedBox(height: AppSpace.sm),
          ];
          if (blocks.isNotEmpty) blocks.add(const SizedBox(height: AppSpace.md));
          blocks.add(widget.cards ? SectionCard(title: s.label, children: children) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks);
      },
    );
  }
}

class _FieldInput extends ConsumerWidget {
  const _FieldInput({required this.field, required this.model, this.recordId});
  final FieldConfig field;
  final FormModel model;
  final String? recordId;

  String? get _error {
    final e = model.errors[field.name];
    if (e != null) return e;
    for (final x in model.errors.entries) {
      if (x.key.startsWith('${field.name}.')) return x.value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = field;
    if (f.compute != null) return _ReadOnly(label: f.label, value: model.computed(f), helper: f.hint);
    if (model.locked(f)) return _ReadOnly(label: f.label, value: model.text(f.name), helper: 'Worked out from the salary structure when you save');
    if (f.variantOf != null) return _variant(context, ref);

    switch (f.type) {
      case FieldType.checkbox:
        return _Check(label: f.label, hint: f.hint, value: model[f.name] == true, error: _error, onChanged: (v) => model.set(f.name, v));
      case FieldType.select:
        return _select(context);
      case FieldType.date:
        final now = DateTime.now();
        return DateField(
          label: f.label,
          required: f.required,
          helper: f.hint,
          value: Dates.parseDay(model.text(f.name)),
          firstDate: DateTime(1940),
          lastDate: f.maxToday ? now : DateTime(now.year + 30),
          clearable: !f.required,
          errorText: _error,
          onChanged: (d) => model.set(f.name, d == null ? '' : Dates.api(d)),
        );
      case FieldType.month:
        return MonthField(label: f.label, required: f.required, helper: f.hint, errorText: _error, value: model.text(f.name), onChanged: (v) => model.set(f.name, v));
      case FieldType.time:
        return TimeField(label: f.label, required: f.required, helper: f.hint, errorText: _error, value: model.text(f.name), onChanged: (v) => model.set(f.name, v));
      case FieldType.reference:
        return _reference(context, ref);
      case FieldType.multiReference:
        return _MultiReference(field: f, ids: _strings(model[f.name]), error: _error, onChanged: (v) => model.set(f.name, v));
      case FieldType.lines:
        return LinesField(field: f, rows: _rows(model[f.name]), error: _error, onChanged: (v) => model.set(f.name, v));
      case FieldType.variants:
        return VariantsField(
          field: f,
          rows: _rows(model[f.name]),
          error: _error,
          skuPrefix: model.text('itemCode').isNotEmpty ? model.text('itemCode') : model.text('name'),
          categoryId: model.text('categoryId'),
          onChanged: (v) {
            model.set(f.name, v);
            if (v.isNotEmpty && model['hasVariants'] == false) model.set('hasVariants', true);
          },
        );
      case FieldType.permissions:
        return PermissionsField(field: f, keys: _strings(model[f.name]).toSet(), error: _error, onChanged: (v) => model.set(f.name, v.toList()));
      case FieldType.image:
        return _ImageInput(field: f, model: model, recordId: recordId);
      case FieldType.text || FieldType.textarea || FieldType.number || FieldType.money || FieldType.email || FieldType.tel:
        return _TextInput(field: f, model: model, error: _error);
    }
  }

  static List<Json> _rows(dynamic v) => [if (v is List) for (final r in v) asJson(r)];
  static List<String> _strings(dynamic v) => [if (v is List) for (final r in v) r.toString()];

  Widget _select(BuildContext context) {
    final f = field;
    final value = model.text(f.name);
    final chosen = f.options.where((o) => o.value == value).firstOrNull;
    final canClear = !f.required && f.defaultValue == null && value.isNotEmpty && !f.options.any((o) => o.value.isEmpty);
    return RecordPickerField(
      label: f.label,
      required: f.required,
      helper: f.hint,
      errorText: _error,
      icon: AppIcons.chevronDown,
      value: chosen?.label ?? (value.isEmpty ? null : value),
      onClear: canClear ? () => model.set(f.name, '') : null,
      onTap: () async {
        final o = await pickOption(context, title: f.label, options: f.options, selected: value);
        if (o != null) model.set(f.name, o.value);
      },
    );
  }

  Widget _reference(BuildContext context, WidgetRef ref) {
    final f = field;
    final cfg = f.reference!;
    final id = model.text(f.name);
    final record = id.isEmpty ? null : ref.watch(lookupRecordProvider((cfg.resource, cfg.url, id)));
    return RecordPickerField(
      label: f.label,
      required: f.required,
      helper: f.hint,
      errorText: _error,
      value: record == null ? null : (record.isLoading ? 'Loading…' : (record.value == null ? 'Selected' : recordLabel(record.value!, cfg))),
      onClear: f.required ? null : () => model.set(f.name, ''),
      onTap: () async {
        final r = await pickReference(context, cfg, title: f.label);
        if (r == null) return;
        model.set(f.name, r.str('id'));
        // The size/colour belonged to the item chosen before.
        for (final x in model.fields.where((x) => x.variantOf == f.name).toList()) {
          model.set(x.name, '');
        }
      },
    );
  }

  Widget _variant(BuildContext context, WidgetRef ref) {
    final itemId = model.text(field.variantOf!);
    final item = itemId.isEmpty ? null : ref.watch(lookupRecordProvider(('items', null, itemId))).value;
    final options = variantOptions(item);
    final sku = model.text(field.name);
    return RecordPickerField(
      label: field.label,
      helper: field.hint,
      errorText: _error,
      enabled: options.isNotEmpty,
      icon: AppIcons.chevronDown,
      placeholder: itemId.isEmpty ? 'Choose the item first' : (options.isEmpty ? 'This item has no sizes or colours' : 'Select'),
      value: options.where((o) => o.value == sku).firstOrNull?.label ?? (sku.isEmpty ? null : sku),
      onClear: () => model.set(field.name, ''),
      onTap: () async {
        final o = await pickOption(context, title: field.label, options: options, selected: sku);
        if (o != null) model.set(field.name, o.value);
      },
    );
  }
}

/// A text box bound to the model: what is typed goes in, and a value changed
/// elsewhere (a generated password, a workspace default) shows up.
class _TextInput extends StatefulWidget {
  const _TextInput({required this.field, required this.model, this.error});
  final FieldConfig field;
  final FormModel model;
  final String? error;

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final _c = TextEditingController(text: widget.model.text(widget.field.name));

  String get _value => widget.model.text(widget.field.name);

  @override
  void didUpdateWidget(covariant _TextInput old) {
    super.didUpdateWidget(old);
    if (_value == _c.text || _value == _c.text.replaceAll(',', '')) return;
    // Not during build: the text field may be listening to the controller.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.text = _value;
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final number = f.type == FieldType.number || f.type == FieldType.money;
    return AppTextField(
      label: f.label,
      required: f.required,
      controller: _c,
      hint: f.placeholder,
      helper: f.hint,
      errorText: widget.error,
      prefixIcon: f.type == FieldType.money ? AppIcons.rupee : null,
      maxLines: f.type == FieldType.textarea ? 5 : 1,
      minLines: f.type == FieldType.textarea ? 2 : null,
      textCapitalization: f.type == FieldType.textarea ? TextCapitalization.sentences : TextCapitalization.none,
      keyboardType: switch (f.type) {
        FieldType.number || FieldType.money => const TextInputType.numberWithOptions(decimal: true),
        FieldType.email => TextInputType.emailAddress,
        FieldType.tel => TextInputType.phone,
        FieldType.textarea => TextInputType.multiline,
        _ => TextInputType.text,
      },
      inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
      suffix: f.generatePassword
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Copy', icon: const Icon(AppIcons.copy, size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: _c.text))),
              IconButton(tooltip: 'New password', icon: const Icon(AppIcons.refresh, size: 20), onPressed: () => widget.model.set(f.name, FormModel.generatePassword())),
            ])
          : null,
      onChanged: (v) => widget.model.set(f.name, f.type == FieldType.number ? v.replaceAll(',', '') : v),
    );
  }
}

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.label, required this.value, this.helper});
  final String label;
  final String value;
  final String? helper;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FieldLabel(label),
        InputDecorator(
          decoration: InputDecoration(enabled: false, fillColor: AppColors.surfaceMuted, helperText: helper, helperStyle: AppText.caption, helperMaxLines: 3),
          child: Text(value.isEmpty ? '—' : value, style: AppText.body.copyWith(color: AppColors.textSecondary)),
        ),
      ]);
}

class _Check extends StatelessWidget {
  const _Check({required this.label, required this.value, required this.onChanged, this.hint, this.error});
  final String label;
  final String? hint;
  final bool value;
  final String? error;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: () => onChanged(!value),
          borderRadius: AppRadius.control,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: AppText.body),
                if (hint != null) Text(hint!, style: AppText.caption),
                if (error != null) Text(error!, style: AppText.caption.copyWith(color: AppColors.danger)),
              ]),
            ),
            const SizedBox(width: AppSpace.md),
            Switch(value: value, onChanged: onChanged),
          ]),
        ),
      );
}

class _MultiReference extends ConsumerWidget {
  const _MultiReference({required this.field, required this.ids, required this.onChanged, this.error});
  final FieldConfig field;
  final List<String> ids;
  final String? error;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = field.reference!;
    final names = <String>[];
    for (final id in ids) {
      final r = ref.watch(lookupRecordProvider((cfg.resource, cfg.url, id))).value;
      if (r != null) names.add(recordLabel(r, cfg));
    }
    return RecordPickerField(
      label: field.label,
      required: field.required,
      helper: field.hint,
      errorText: error,
      icon: AppIcons.checklist,
      value: ids.isEmpty ? null : (names.length == ids.length ? names.join(', ') : '${ids.length} chosen'),
      onTap: () async {
        final picked = await pickMany(context, config: cfg, title: field.label, selected: ids);
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// "HH:mm" from the clock.
class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged, this.required = false, this.helper, this.errorText});
  final String label;
  final String value;
  final bool required;
  final String? helper;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => RecordPickerField(
        label: label,
        required: required,
        helper: helper,
        errorText: errorText,
        icon: AppIcons.clock,
        placeholder: 'Choose a time',
        value: value.isEmpty ? null : value,
        onClear: required ? null : () => onChanged(''),
        onTap: () async {
          final t = await pickTime(context, value);
          if (t != null) onChanged(t);
        },
      );
}

Future<String?> pickTime(BuildContext context, String current) async {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(current);
  final t = await showTimePicker(
    context: context,
    initialTime: m == null ? const TimeOfDay(hour: 9, minute: 0) : TimeOfDay(hour: int.parse(m[1]!) % 24, minute: int.parse(m[2]!) % 60),
    builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  return t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

typedef PickedPhoto = ({Uint8List bytes, String filename});

/// Takes or chooses a photo, shrunk to fit the server's 2 MB limit. Returns
/// null when dismissed.
Future<PickedPhoto?> pickPhoto(BuildContext context) async {
  final source = await showAppSheet<ImageSource>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(AppIcons.camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
      ListTile(leading: const Icon(AppIcons.gallery), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
      const SizedBox(height: AppSpace.lg),
    ]),
  );
  if (source == null) return null;
  try {
    // Resizing also turns HEIC and WebP into JPEG, which the server accepts.
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (context.mounted) Toast.show(context, 'That photo is larger than 2 MB. Choose a smaller one.');
      return null;
    }
    final png = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
    return (bytes: bytes, filename: png ? 'photo.png' : 'photo.jpg');
  } on PlatformException {
    if (context.mounted) Toast.show(context, "Can't open the camera or gallery. Allow access in the phone's settings.");
    return null;
  }
}

/// The photo stored at a path, or null when there is none.
final storedImageProvider = FutureProvider.autoDispose.family<Uint8List?, String>((ref, path) async {
  try {
    return await ref.watch(apiClientProvider).getBytes(path);
  } catch (_) {
    return null;
  }
});

class _ImageInput extends ConsumerWidget {
  const _ImageInput({required this.field, required this.model, this.recordId});
  final FieldConfig field;
  final FormModel model;
  final String? recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changed = model.images.containsKey(field.name);
    final stamp = model.text(field.name);
    final stored = !changed && recordId != null && stamp.isNotEmpty
        ? ref.watch(storedImageProvider('${field.imageUrl!.replaceFirst(':id', recordId!)}?v=${Uri.encodeQueryComponent(stamp)}')).value
        : null;
    final bytes = changed ? model.images[field.name]?.bytes : stored;
    return Row(children: [
      CircleAvatar(
        radius: 34,
        backgroundColor: AppColors.surfaceMuted,
        backgroundImage: bytes == null ? null : MemoryImage(bytes),
        child: bytes == null ? const Icon(AppIcons.person, color: AppColors.textTertiary) : null,
      ),
      const SizedBox(width: AppSpace.lg),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(field.label, style: AppText.label.copyWith(color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.sm, children: [
            AppButton.secondary(
              label: bytes == null ? 'Add photo' : 'Change',
              compact: true,
              onPressed: () async {
                final photo = await pickPhoto(context);
                if (photo != null) model.setImage(field.name, photo);
              },
            ),
            if (bytes != null) AppButton.ghost(label: 'Remove', compact: true, onPressed: () => model.setImage(field.name, null)),
          ]),
        ]),
      ),
    ]);
  }
}
