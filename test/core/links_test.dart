import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/routing/links.dart';

void main() {
  group('backend web hrefs → app routes', () {
    test('notification links open the approval request', () {
      expect(appRouteForWebHref('/approvals/queue?open=65f0c0ffee0000000000abcd'), '/approvals/request/65f0c0ffee0000000000abcd');
      expect(appRouteForWebHref('/approvals/queue'), '/approvals');
    });

    test('KPI drill-throughs keep their filters', () {
      expect(appRouteForWebHref('/sales-invoices?outstanding=true'), '/docs/sales-invoices?outstanding=true');
      expect(appRouteForWebHref('/sales-orders?pendingInvoice=true&fromDate=2026-04-01&toDate=2026-04-30'), '/docs/sales-orders?pendingInvoice=true&fromDate=2026-04-01&toDate=2026-04-30');
      expect(appRouteForWebHref('/receipts?fromDate=2026-11-01'), '/pay/receipts?fromDate=2026-11-01');
      expect(appRouteForWebHref('/reports/stock-summary?stockFilter=LOW'), '/reports/stock-summary?stockFilter=LOW');
      expect(appRouteForWebHref('/customers'), '/masters/customers');
    });

    test('record links', () {
      expect(appRouteForWebHref('/purchase-orders/abc123'), '/docs/purchase-orders/abc123');
      expect(appRouteForWebHref('/hr-employees/e1'), '/masters/hr-employees/e1');
      expect(appRouteForWebHref('/hr/me/leave'), '/hr/me/leave');
    });

    test('screens the app does not have return null', () {
      expect(appRouteForWebHref('/hr/payroll/123'), isNull);
      expect(appRouteForWebHref('/settings/print-formats'), isNull);
      expect(appRouteForWebHref(''), isNull);
      expect(appRouteForWebHref(null), isNull);
    });
  });
}
