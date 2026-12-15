import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:nexora/core/network/api_client.dart';
import 'package:nexora/core/network/api_exception.dart';
import 'package:nexora/core/permissions/access.dart';
import 'package:nexora/core/utils/json.dart';
import 'package:nexora/shared/forms/form_config.dart';
import 'package:nexora/shared/forms/form_model.dart';

/// Tests that talk to a real NEXORA server. They write records, so they only
/// ever run against one on this computer:
///
///   NEXORA_LIVE_URL=http://localhost:3111 NEXORA_LIVE_EMAIL=… NEXORA_LIVE_PASSWORD=… flutter test test/live
///
/// The server must use a throw-away database. See docs/LIVE_TESTS.md.
final liveUrl = Platform.environment['NEXORA_LIVE_URL'] ?? '';

final String? skipLive = liveUrl.isEmpty
    ? 'set NEXORA_LIVE_URL to run'
    : (RegExp(r'^http://(localhost|127\.0\.0\.1|10\.0\.2\.2):').hasMatch(liveUrl) ? null : 'only a server on this computer may be written to');

const everything = Access(permissions: {'*'}, products: {'ERP', 'HRMS'});

Future<ApiClient> signIn({String? email, String? password}) async {
  FormCatalog.parse(File('assets/forms/forms.json').readAsStringSync());
  final api = ApiClient(baseUrl: liveUrl, cookieJar: CookieJar());
  await api.post('/api/auth/login', body: {'email': email ?? Platform.environment['NEXORA_LIVE_EMAIL'], 'password': password ?? Platform.environment['NEXORA_LIVE_PASSWORD']});
  return api;
}

String say(Object e) => e is ApiException ? '${e.status} ${e.code}: ${e.displayMessage} ${e.fieldErrors}' : '$e';

/// Fills a form as a person would: every field that shows gets a plausible
/// value, links point at the first record there is.
class Filler {
  Filler(this.api);
  final ApiClient api;
  static int _n = DateTime.now().millisecondsSinceEpoch % 100000;

  static String unique() => '${_n++}';

  Future<String?> first(RefConfig ref, {int at = 0}) async {
    final [path, ...key] = (ref.url ?? '/api/masters/${ref.resource}?pageSize=50&status=ACTIVE').split('#');
    final res = await api.get(path);
    Object? data = res.data;
    if (data is! List) {
      for (final k in (key.firstOrNull ?? 'items').split('.')) {
        data = asJson(data)[k];
      }
    }
    final items = data is List ? data : const <Object?>[];
    return items.length <= at ? (items.isEmpty ? null : asJson(items.first).str('id')) : asJson(items[at]).str('id');
  }

  Future<FormModel> fill(List<SectionConfig> sections, {Json given = const {}, Json? record, bool optional = true, bool editing = false}) async {
    final m = FormModel(sections: sections, access: everything, editing: editing, record: record);
    for (final f in m.fields.toList()) {
      if (given.containsKey(f.name)) {
        m.set(f.name, given[f.name]);
        continue;
      }
      if (record?.path(f.name) != null || f.isLocal || f.compute != null || f.type == FieldType.image) continue;
      if (!f.required && !optional) continue;
      if (!f.required && m[f.name] != null && m[f.name] != '' && m[f.name] != false && m[f.name] != '0') continue;
      final v = await _value(f, m);
      if (v != null) m.set(f.name, v);
    }
    return m;
  }

  Future<Object?> _value(FieldConfig f, FormModel m) async {
    final n = f.name.toLowerCase();
    switch (f.type) {
      case FieldType.text || FieldType.textarea:
        if (n.contains('gstin')) return f.required ? '24AAACC1206D1ZM' : null;
        if (n.contains('pan')) return f.required ? 'AAACC1206D' : null;
        if (n.contains('ifsc')) return 'HDFC0001234';
        if (n.contains('pincode')) return '380001';
        if (n.contains('account') && n.contains('number')) return '12345678${unique()}';
        if (n.contains('aadhaar') || n.contains('uan') || n.contains('esi') || n.contains('website') || n.contains('url')) return null;
        if (n.contains('state')) return 'Gujarat';
        if (n.contains('country')) return 'India';
        return '${f.label} ${unique()}';
      case FieldType.email:
        return 'person${unique()}@example.test';
      case FieldType.tel:
        return '98765${unique().padLeft(5, '0').substring(0, 5)}';
      case FieldType.money:
        return '150.50';
      case FieldType.number:
        return f.required ? '5' : null;
      case FieldType.date:
        return DateTime.now().toIso8601String().substring(0, 10);
      case FieldType.time:
        return n.contains('end') ? '18:00' : '09:00';
      case FieldType.month:
        return DateTime.now().toIso8601String().substring(0, 7);
      case FieldType.select:
        return f.options.where((o) => o.value.isNotEmpty).firstOrNull?.value;
      case FieldType.reference:
        return f.required ? first(f.reference!) : null;
      case FieldType.multiReference:
        final id = await first(f.reference!);
        return id == null ? null : [id];
      case FieldType.lines:
        return [
          {
            for (final c in f.columns)
              c.name: switch (c.type) {
                'number' => '1',
                'money' => '100',
                'select' => c.options.first.value,
                'reference' => await first(c.reference!),
                'variant' => null,
                _ => '${c.label} ${unique()}',
              },
          },
        ];
      case FieldType.permissions:
        return ['items.view'];
      default:
        return null;
    }
  }
}
