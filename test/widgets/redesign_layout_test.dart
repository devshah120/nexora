import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/theme/app_theme.dart';
import 'package:nexora/features/approvals/data/approval_models.dart';
import 'package:nexora/features/approvals/presentation/widgets/approval_widgets.dart';
import 'package:nexora/features/documents/data/document_models.dart';
import 'package:nexora/features/documents/presentation/document_hero.dart';
import 'package:nexora/shared/catalog.dart';

/// The redesigned headers and rows must not overflow on a small phone,
/// even with the system font at 1.3x, and must show the server's figures
/// exactly as sent.
void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1.3}) async {
    await tester.binding.setSurfaceSize(const Size(340, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(340, 1400), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  // Shape of GET /api/documents/sales-invoices/:id (document service).
  const invoice = DocumentRecord({
    'id': 'd1',
    'documentNumber': 'INV-2026-2027-000123',
    'documentDate': '2026-12-01T00:00:00.000Z',
    'dueDate': '2026-12-31T00:00:00.000Z',
    'status': 'POSTED',
    'customer': {'name': 'Shreeji Textiles and Garments Private Limited', 'code': 'C-0042'},
    'totals': {'grandTotal': '125430.50', 'cgstAmount': '9500.00', 'sgstAmount': '9500.00', 'igstAmount': '0'},
    'paidAmount': '50000.00',
    'dueAmount': '75430.50',
    'intraState': true,
  }, partyField: 'customer');

  testWidgets('document hero shows the server total and settlement without overflow', (tester) async {
    await pump(tester, const DocumentHero(doc: invoice, type: DocTypes.salesInvoices));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('1,25,430.50'), findsOneWidget);
    expect(find.textContaining('75,430.50'), findsOneWidget);
  });

  testWidgets('a draft hides the settlement bar', (tester) async {
    final draft = DocumentRecord({...invoice.j, 'status': 'DRAFT'}, partyField: 'customer');
    await pump(tester, DocumentHero(doc: draft, type: DocTypes.salesInvoices));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('75,430.50'), findsNothing);
  });

  testWidgets('approval card fits a narrow screen with large text', (tester) async {
    final r = ApprovalRequest.fromJson(const {
      'id': 'a1',
      'requestNo': 'APR-000981',
      'documentLabel': 'Purchase Order',
      'recordNumber': 'PO-2026-2027-000045',
      'summary': 'Raw cotton yarn, 40s count, for the winter production batch',
      'amount': '845000.00',
      'requestedByName': 'Meenakshi Raghunathan',
      'departmentName': 'Procurement and Vendor Management',
      'requestedAt': '2026-12-10T09:30:00.000Z',
      'status': 'PENDING',
      'displayStatus': 'PARTIALLY_APPROVED',
      'currentStage': 2,
      'stageCount': 3,
      'waitingFor': 'Finance Head',
      'canAct': true,
      'stages': [
        {'stage': 1, 'status': 'APPROVED', 'approver': 'Reporting Manager'},
        {'stage': 2, 'status': 'PENDING', 'approver': 'Finance Head'},
        {'stage': 3, 'status': 'WAITING', 'approver': 'Owner'},
      ],
    });
    await pump(tester, ApprovalCard(request: r, onTap: () {}));
    expect(tester.takeException(), isNull);
    expect(find.text('Needs your decision'), findsOneWidget);
    expect(find.textContaining('8,45,000.00'), findsOneWidget);
  });
}
