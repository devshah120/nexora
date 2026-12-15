import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../shared/forms/form_config.dart';

/// A module the website hand-codes (leave, claims, expenses, users …),
/// described instead of drawn: where its records come from, how one reads,
/// and what can be done to it. `op_screens.dart` draws them all, so every
/// module gets the same list, record view, forms, approval notices and
/// permission checks. The server still makes every decision.

typedef OpRun = Future<ApiResponse> Function(ApiClient api, Json record, Json values);

/// How a record reads in a list and at the top of its own screen.
class OpRow {
  const OpRow({required this.title, this.subtitle = '', this.meta = '', this.amount, this.status = ''});
  final String title;
  final String subtitle;
  final String meta;

  /// An amount exactly as the server sent it.
  final String? amount;
  final String status;
}

class OpLine {
  const OpLine(this.title, {this.detail = '', this.amount, this.strong = false});
  final String title;
  final String detail;
  final String? amount;
  final bool strong;
}

/// One card on a record's screen. Rows without a value are left out.
class OpSection {
  const OpSection(this.title, {this.rows = const [], this.lines = const []});
  final String title;
  final List<(String, String)> rows;
  final List<OpLine> lines;
}

class OpFilter {
  const OpFilter(this.label, this.query);
  final String label;
  final Map<String, String> query;

  /// "All" plus one chip per status.
  static List<OpFilter> statuses(List<String> values, {bool all = true, Map<String, String> labels = const {}}) =>
      [if (all) const OpFilter('All', {}), for (final v in values) OpFilter(labels[v] ?? humanize(v), {'status': v})];
}

class OpAction {
  const OpAction(
    this.label, {
    required this.run,
    this.anyOf = const [],
    this.when,
    this.form,
    this.initial,
    this.message,
    this.preview,
    this.submitLabel,
    this.done,
    this.danger = false,
    this.fullScreen = false,
    this.closes = false,
    this.primary = false,
  });

  final String label;
  final OpRun run;

  /// Offered when the user holds any of these.
  final List<String> anyOf;
  final bool Function(Json record)? when;

  /// What it asks for; null asks only for a confirmation.
  final List<SectionConfig> Function(Json record)? form;

  /// Values the form starts from.
  final Json Function(Json record)? initial;
  final String Function(Json record)? message;

  /// Asks the server what would happen and shows it for confirmation.
  final Future<String> Function(ApiClient api, Json record, Json values)? preview;
  final String? submitLabel;

  /// Said on success when the server says nothing itself.
  final String? done;
  final bool danger;

  /// A long form gets its own screen instead of a sheet.
  final bool fullScreen;

  /// The record is gone afterwards.
  final bool closes;

  /// A button at the bottom instead of an entry in the menu.
  final bool primary;
}

/// A file kept with a record, such as the photo of a claim's bill.
class OpFile {
  const OpFile({required this.label, required this.path, this.fileName, this.mime = '', this.canUpload = false, this.uploadAnyOf = const []});
  final String label;

  /// Serves the file on GET and takes a new one on POST.
  final String path;

  /// Null when nothing is stored yet.
  final String? fileName;
  final String mime;
  final bool canUpload;
  final List<String> uploadAnyOf;
}

class OpModule {
  const OpModule({
    required this.key,
    required this.title,
    required this.singular,
    required this.icon,
    required this.anyOf,
    required this.list,
    required this.row,
    this.query = const {},
    this.filters = const [],
    this.search,
    this.paged = false,
    this.month = false,
    this.items,
    this.summary,
    this.sections,
    this.file,
    this.detail,
    this.unwrap,
    this.create,
    this.actions = const [],
    this.actionsFor,
    this.listActions = const [],
    this.keywords = '',
    this.idField = 'id',
  });

  /// The last part of its address in the app: `/ops/<key>`.
  final String key;
  final String title;
  final String singular;
  final IconData icon;

  /// Rights that open the screen.
  final List<String> anyOf;

  /// The endpoint its records come from.
  final String list;
  final Map<String, String> query;
  final List<OpFilter> filters;

  /// Hint of the search box; null = none. Lists that arrive whole are
  /// searched on the phone.
  final String? search;
  final bool paged;

  /// Works a month at a time: `year` and `month` are sent, last month first.
  final bool month;
  final List<Json> Function(dynamic data)? items;

  /// A line above the list, from the same response.
  final String Function(Json data)? summary;
  final OpRow Function(Json record) row;
  final List<OpSection> Function(Json record)? sections;
  final OpFile Function(Json record)? file;

  /// Endpoint of one record; null = the list's row is all there is.
  final String Function(String id)? detail;
  final Json Function(Json data)? unwrap;

  /// Adds a record; its `record` argument is empty.
  final OpAction? create;
  final List<OpAction> actions;

  /// Actions that depend on the record, e.g. one per leave type.
  final List<OpAction> Function(Json record)? actionsFor;
  final List<OpAction> listActions;
  final String keywords;
  final String idField;
}

/* Helpers the module definitions share. */

String todayKey() => Dates.api(DateTime.now());

/// "2026-03" under [name] becomes the numbers the server asks for.
Json splitMonth(Json values, String name, {String year = 'year', String month = 'month'}) {
  final v = values.str(name);
  final out = Json.of(values)..remove(name);
  if (v.length == 7) {
    out[year] = int.parse(v.substring(0, 4));
    out[month] = int.parse(v.substring(5));
  }
  return out;
}

String monthOf(num year, num month) => month < 1 || month > 12 ? '' : Dates.month(DateTime(year.toInt(), month.toInt()));

List<FieldOption> optionsOf(List<String> values, {Map<String, String> labels = const {}}) => [for (final v in values) FieldOption(v, labels[v] ?? humanize(v))];

List<SectionConfig> oneSection(List<FieldConfig> fields) => [SectionConfig('', fields)];

const employeeRef = RefConfig('hr-employees');

/// Approve and reject as every HR request has them.
List<OpAction> decisions({required List<String> anyOf, required String path, required bool Function(Json r) when, String approved = 'Approved', String rejected = 'Rejected'}) => [
      OpAction(
        'Approve',
        primary: true,
        anyOf: anyOf,
        when: when,
        form: (_) => oneSection(const [FieldConfig('note', 'Note', FieldType.textarea)]),
        run: (api, r, v) => api.post('$path/${r.str('id')}', body: {...v, 'action': 'approve'}),
        done: approved,
      ),
      OpAction(
        'Reject',
        primary: true,
        danger: true,
        anyOf: anyOf,
        when: when,
        form: (_) => oneSection(const [FieldConfig('note', 'Why', FieldType.textarea, required: true, minLength: 3)]),
        run: (api, r, v) => api.post('$path/${r.str('id')}', body: {...v, 'action': 'reject'}),
        done: rejected,
      ),
    ];
