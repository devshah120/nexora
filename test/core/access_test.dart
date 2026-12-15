import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/permissions/access.dart';

void main() {
  group('Access mirrors src/lib/products.ts', () {
    test('product of a permission key', () {
      expect(Access.productFor('hr-employees.view'), 'HRMS');
      expect(Access.productFor('sales-invoices.view'), 'ERP');
      expect(Access.productFor('approvals.view'), isNull);
      expect(Access.productFor('approval-groups.view'), isNull);
      expect(Access.productFor('users.view'), isNull);
      expect(Access.productFor('*'), isNull);
    });

    test("Owner's * is limited to the products bought", () {
      const erpOnly = Access(permissions: {'*'}, products: {'ERP'});
      expect(erpOnly.can('sales-invoices.view'), isTrue);
      expect(erpOnly.can('hr-self-leave.view'), isFalse);
      expect(erpOnly.can('approvals.view'), isTrue);

      const hrOnly = Access(permissions: {'*'}, products: {'HRMS'});
      expect(hrOnly.can('sales-invoices.view'), isFalse);
      expect(hrOnly.can('hr-payroll.view'), isTrue);
    });

    test('a role holds only what it was granted', () {
      const clerk = Access(permissions: {'sales-invoices.view', 'hr-self-leave.view'}, products: {'ERP', 'HRMS'});
      expect(clerk.can('sales-invoices.view'), isTrue);
      expect(clerk.can('sales-invoices.create'), isFalse);
      expect(clerk.canAny(['purchase-orders.view', 'hr-self-leave.view']), isTrue);
      expect(clerk.isOwner, isFalse);
    });
  });
}
