import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../core/utils/json.dart';

/// Dart side of the website's form definitions (`FieldConfig`,
/// `SectionConfig` and `ResourceUi` in `src/lib/resources/ui/types.ts`).
///
/// The definitions are exported from the ERP repo into
/// `assets/forms/forms.json`, so a master's create and edit screen has the
/// same fields, choices, defaults and rights as the website without being
/// written twice. Screens the website hand-codes (leave, claims, expenses …)
/// declare their fields with the same classes.

enum FieldType {
  text,
  textarea,
  number,
  money,
  email,
  tel,
  select,
  reference,
  checkbox,
  variants,
  date,
  lines,
  image,
  multiReference,

  /// App only: a 24-hour "HH:mm" typed on the website, picked from a clock here.
  time,

  /// App only: a month, held as "yyyy-MM".
  month,

  /// App only: a list of permission keys (the role form).
  permissions,
}

class FieldOption {
  const FieldOption(this.value, this.label);
  final String value;
  final String label;

  static List<FieldOption> listOf(Json j, String key) => [for (final o in j.list(key)) FieldOption(o.str('value'), o.str('label'))];
}

/// Which records a reference field offers.
class RefConfig {
  const RefConfig(this.resource, {this.labelField = 'name', this.url, this.defaultLabel, this.detailField});
  final String resource;
  final String labelField;

  /// Loads `{ items }` from here instead of the master's list.
  final String? url;

  /// Preselected on a new record.
  final String? defaultLabel;
  final String? detailField;

  static RefConfig? of(Json j) {
    final r = j.objOrNull('reference');
    if (r == null) return null;
    return RefConfig(r.str('resource'), labelField: r.str('labelField', 'name'), url: r.strOrNull('url'), defaultLabel: r.strOrNull('defaultLabel'), detailField: r.strOrNull('detailField'));
  }
}

/// One column of a "lines" field.
class LineColumn {
  const LineColumn(this.name, this.label, this.type, {this.options = const [], this.reference, this.itemColumn, this.required = false, this.placeholder, this.defaultValue});
  final String name;
  final String label;

  /// text | number | money | reference | variant | select
  final String type;
  final List<FieldOption> options;
  final RefConfig? reference;
  final String? itemColumn;
  final bool required;
  final String? placeholder;
  final Object? defaultValue;

  factory LineColumn.fromJson(Json j) => LineColumn(
        j.str('name'),
        j.str('label'),
        j.str('type', 'text'),
        options: FieldOption.listOf(j, 'options'),
        reference: RefConfig.of(j),
        itemColumn: j.strOrNull('itemColumn'),
        required: j.boolean('required'),
        placeholder: j.strOrNull('placeholder'),
        defaultValue: j['defaultValue'],
      );
}

class FieldConfig {
  const FieldConfig(
    this.name,
    this.label,
    this.type, {
    this.required = false,
    this.hint,
    this.placeholder,
    this.options = const [],
    this.reference,
    this.sendBlank = false,
    this.permissions = const [],
    this.imageUrl,
    this.imageVersionField,
    this.generatePassword = false,
    this.defaultValue,
    this.columns = const [],
    this.addLabel,
    this.variantOf,
    this.compute,
    this.showWhenField,
    this.showWhenValues = const [],
    this.maxToday = false,
    this.minLength = 0,
  });

  final String name;
  final String label;
  final FieldType type;
  final bool required;
  final String? hint;
  final String? placeholder;
  final List<FieldOption> options;
  final RefConfig? reference;
  final bool sendBlank;

  /// Shown and sent only when the user holds all of these.
  final List<String> permissions;
  final String? imageUrl;
  final String? imageVersionField;
  final bool generatePassword;
  final Object? defaultValue;
  final List<LineColumn> columns;
  final String? addLabel;

  /// Picks one of the size/colour SKUs of the item chosen in this field.
  final String? variantOf;

  /// Worked out by the server from the rest of the form; shown, never sent.
  final String? compute;
  final String? showWhenField;
  final List<String> showWhenValues;

  /// Dates: nothing later than today.
  final bool maxToday;
  final int minLength;

  bool get isList => type == FieldType.lines || type == FieldType.variants || type == FieldType.multiReference || type == FieldType.permissions;

  /// A name starting with "_" only steers the form (what shows) and is not sent.
  bool get isLocal => name.startsWith('_');

  factory FieldConfig.fromJson(Json j) {
    final name = j.str('name');
    var type = FieldType.values.asNameMap()[j.str('type')] ?? FieldType.text;
    final when = j.objOrNull('showWhen');
    final image = j.objOrNull('image');
    // The website types these two as text boxes; a phone has better controls.
    if (type == FieldType.text && (name == 'startTime' || name == 'endTime')) type = FieldType.time;
    if (type == FieldType.text && (name == 'validUntil' || RegExp('date', caseSensitive: false).hasMatch(name))) type = FieldType.date;
    return FieldConfig(
      name,
      j.str('label'),
      type,
      required: j.boolean('required'),
      hint: j.strOrNull('hint'),
      placeholder: j.strOrNull('placeholder'),
      options: FieldOption.listOf(j, 'options'),
      reference: RefConfig.of(j),
      sendBlank: j.boolean('sendBlank'),
      permissions: j.strings('permissions'),
      imageUrl: image?.strOrNull('url'),
      imageVersionField: image?.strOrNull('versionField'),
      generatePassword: j.str('generate') == 'password',
      defaultValue: j['defaultValue'],
      columns: j.list('columns').map(LineColumn.fromJson).toList(),
      addLabel: j.strOrNull('addLabel'),
      variantOf: j.strOrNull('variantOf'),
      compute: j.strOrNull('compute'),
      showWhenField: when?.strOrNull('field'),
      showWhenValues: when?.strings('values') ?? const [],
    );
  }
}

class SectionConfig {
  const SectionConfig(this.label, this.fields, {this.description, this.createOnly = false, this.permissions = const []});
  final String label;
  final List<FieldConfig> fields;
  final String? description;
  final bool createOnly;
  final List<String> permissions;

  factory SectionConfig.fromJson(Json j) => SectionConfig(
        j.str('label'),
        j.list('fields').map(FieldConfig.fromJson).toList(),
        description: j.strOrNull('description'),
        createOnly: j.boolean('createOnly'),
        permissions: j.strings('permissions'),
      );
}

/// One column of a master's list: what a row says about its record.
class ColumnConfig {
  const ColumnConfig(this.key, this.label, this.type, {this.labels = const {}, this.reference});
  final String key;
  final String label;

  /// text | badge | money | number | date | count | label | reference | yesno
  final String type;
  final Map<String, String> labels;
  final RefConfig? reference;

  factory ColumnConfig.fromJson(Json j) => ColumnConfig(
        j.str('key'),
        j.str('label'),
        j.str('type', 'text'),
        labels: {for (final e in j.obj('labels').entries) e.key: e.value.toString()},
        reference: RefConfig.of(j),
      );
}

/// A master's form and rights.
class ResourceForm {
  const ResourceForm({
    required this.key,
    required this.title,
    required this.singular,
    required this.sections,
    required this.titleField,
    required this.createPermission,
    required this.editPermission,
    required this.deletePermission,
    this.columns = const [],
    this.defaultsSection,
    this.defaultsMap = const {},
    this.salarySplit = false,
  });

  final String key;
  final String title;
  final String singular;
  final List<SectionConfig> sections;
  final String titleField;
  final String createPermission;
  final String editPermission;
  final String deletePermission;
  final List<ColumnConfig> columns;

  /// New records start from these workspace settings (form field → setting).
  final String? defaultsSection;
  final Map<String, String> defaultsMap;

  /// The server splits the salary amount into heads by the chosen structure.
  final bool salarySplit;

  Iterable<FieldConfig> get fields => sections.expand((s) => s.fields);

  factory ResourceForm.fromJson(Json j) {
    final p = j.obj('permissions');
    final key = j.str('key');
    final d = j.objOrNull('settingsDefaults');
    return ResourceForm(
      key: key,
      title: j.str('title'),
      singular: j.str('singular'),
      sections: j.list('sections').map(SectionConfig.fromJson).toList(),
      titleField: j.str('titleField', 'name'),
      createPermission: p.str('create', '$key.create'),
      editPermission: p.str('edit', '$key.edit'),
      deletePermission: p.str('delete', '$key.delete'),
      columns: j.list('columns').map(ColumnConfig.fromJson).toList(),
      defaultsSection: d?.strOrNull('section'),
      defaultsMap: {for (final e in (d?.obj('map') ?? const <String, dynamic>{}).entries) e.key: e.value.toString()},
      salarySplit: j.boolean('salarySplit'),
    );
  }
}

/// The fields a sales or purchase document has besides party, date and items.
class DocumentForm {
  const DocumentForm({required this.extraFields, required this.submitLabel});
  final List<FieldConfig> extraFields;

  /// What saving and moving the draft on at once is called, e.g. "Post immediately".
  final String submitLabel;

  factory DocumentForm.fromJson(Json j) => DocumentForm(extraFields: j.list('extraFields').map(FieldConfig.fromJson).toList(), submitLabel: j.str('submitLabel', 'Submit'));
}

class SettingsForm {
  const SettingsForm({required this.key, required this.title, required this.description, required this.usedBy, required this.viewPermission, required this.editPermission, required this.sections});
  final String key;
  final String title;
  final String description;
  final String usedBy;
  final String viewPermission;
  final String editPermission;
  final List<SectionConfig> sections;

  factory SettingsForm.fromJson(Json j) {
    final fields = j.list('fields').map(FieldConfig.fromJson).toList();
    final groups = j.list('groups');
    final sections = groups.isEmpty
        ? [SectionConfig('Settings', fields)]
        : [
            for (final g in groups)
              SectionConfig(g.str('title'), [for (final n in g.strings('fields')) ...fields.where((f) => f.name == n)], description: g.strOrNull('description')),
          ];
    return SettingsForm(
      key: j.str('key'),
      title: j.str('title'),
      description: j.str('description'),
      usedBy: j.str('usedBy'),
      viewPermission: j.str('viewPermission', 'settings.view'),
      editPermission: j.str('editPermission', 'settings.edit'),
      sections: sections,
    );
  }
}

class PermissionModule {
  const PermissionModule(this.key, this.label, this.actions, {this.requires = const []});
  final String key;
  final String label;
  final List<String> actions;

  /// Lookups this module's forms need, granted along with it.
  final List<String> requires;
  List<String> get keys => [for (final a in actions) '$key.$a'];
}

class PermissionGroup {
  const PermissionGroup(this.label, this.modules);
  final String label;
  final List<PermissionModule> modules;
}

/// Every exported form, loaded once at start-up.
class FormCatalog {
  FormCatalog._(this.resources, this.documents, this.settings, this.permissionGroups);
  final Map<String, ResourceForm> resources;
  final Map<String, DocumentForm> documents;
  final Map<String, SettingsForm> settings;
  final List<PermissionGroup> permissionGroups;

  static FormCatalog _current = FormCatalog._({}, {}, {}, []);
  static FormCatalog get current => _current;

  static Future<void> load() async => parse(await rootBundle.loadString('assets/forms/forms.json'));

  static void parse(String source) {
    final j = asJson(jsonDecode(source));
    Map<String, T> each<T>(String key, T Function(Json) map) => {for (final e in j.obj(key).entries) e.key: map(asJson(e.value))};
    _current = FormCatalog._(
      each('resources', ResourceForm.fromJson),
      each('documents', DocumentForm.fromJson),
      each('settings', SettingsForm.fromJson),
      [
        for (final g in j.list('permissionGroups'))
          PermissionGroup(g.str('label'), [for (final m in g.list('modules')) PermissionModule(m.str('key'), m.str('label', m.str('key')), m.strings('actions'), requires: m.strings('requires'))]),
      ],
    );
  }
}
