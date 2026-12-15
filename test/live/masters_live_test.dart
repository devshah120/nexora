import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/network/api_client.dart';
import 'package:nexora/core/utils/json.dart';
import 'package:nexora/features/masters/master_repository.dart';
import 'package:nexora/shared/catalog.dart';
import 'package:nexora/shared/forms/form_config.dart';

import 'live.dart';

/// Records others need come first.
const _order = [
  'units', 'categories', 'brands', 'warehouses', 'branches', 'departments', 'tax-rates', 'payment-terms', 'agents', 'transporters', 'customers', 'vendors', 'items', //
  'hr-departments', 'hr-designations', 'hr-leave-types', 'hr-leave-groups', 'hr-grades', 'hr-shifts', 'hr-holiday-calendars', 'hr-salary-structures', 'hr-employees', 'hr-job-openings', 'hr-contractors', 'hr-contract-workers', //
];

/// Values a made-up one can't satisfy.
Future<Map<String, Object?>> _given(String key, Filler f) async => switch (key) {
      'hr-employees' => {'bloodGroup': 'O+', 'salaryAmount': '40000', 'dateOfJoining': '2026-01-01', 'dateOfBirth': '1995-05-05'},
      'units' => {'unitCode': 'U${Filler.unique()}'},
      'items' => {'hsnCode': '610910'},
      'hr-pay-components' => {'code': 'PC${Filler.unique()}'},
      'coupons' => {'couponCode': 'SAVE${Filler.unique()}', 'discountValue': '10'},
      'combo-products' => {
          'components': [
            for (final at in const [0, 1]) {'itemId': await f.first(const RefConfig('items'), at: at), 'quantity': '1'},
          ],
        },
      'hr-salary-structures' => {
          'lines': [
            {'component': 'BASIC', 'calcType': 'PERCENT_OF_GROSS', 'value': '50'},
            {'component': 'SPECIAL', 'calcType': 'BALANCE', 'value': '0'},
          ],
        },
      _ => const {},
    };

void main() {
  late ApiClient api;
  late MasterRepository repo;
  setUpAll(() async {
    if (skipLive != null) return;
    api = await signIn();
    repo = MasterRepository(api);
  });

  final types = [...Masters.all]..sort((a, b) {
      int at(MasterType t) => _order.contains(t.key) ? _order.indexOf(t.key) : 999;
      return at(a).compareTo(at(b));
    });

  for (final t in types) {
    test('${t.key}: create, read, edit, copy, delete', () async {
      final form = t.form!;
      try {
        final m = await Filler(api).fill(form.sections, given: await _given(t.key, Filler(api)));
        expect(m.validate(), isEmpty);
        final made = await repo.create(t.key, m.payload());
        final id = made.json.str('id');
        expect(id, isNotEmpty);

        final saved = await repo.get(t.key, id);
        expect(MasterLabels.title(saved, t), isNotEmpty);

        // Opening the edit form and saving it unchanged must be accepted.
        final edit = await Filler(api).fill(form.sections, record: saved, optional: false, editing: true);
        expect(edit.validate(), isEmpty);
        await repo.update(t.key, id, edit.payload());

        final again = await repo.get(t.key, id);
        for (final f in form.fields.where((f) => f.name != 'password' && !f.isLocal)) {
          expect('${again.path(f.name)}', '${saved.path(f.name)}', reason: '${f.name} changed by an edit that changed nothing');
        }

        // The first stays for the records that point at it; a grade follows
        // one leave group, so there that one goes.
        if (t == Masters.hrGradeLeaveGroups) {
          await repo.delete(t.key, id);
          return;
        }
        final second = await repo.create(t.key, (await Filler(api).fill(form.sections, given: await _given(t.key, Filler(api)))).payload());
        if (t != Masters.items) await repo.delete(t.key, second.json.str('id'));
      } catch (e) {
        if (e is TestFailure) rethrow;
        fail('${t.key}: ${say(e)}');
      }
    }, skip: skipLive, timeout: const Timeout(Duration(minutes: 2)));
  }
}
