import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/providers.dart';
import 'package:nexora/core/theme/app_theme.dart';
import 'package:nexora/features/approvals/data/approval_models.dart';
import 'package:nexora/features/approvals/data/approval_repository.dart';
import 'package:nexora/features/approvals/presentation/approval_detail_screen.dart';

import '../helpers.dart';

ApprovalDetail detail({bool canAct = false, bool canSendBack = false, bool canResubmit = false, bool canWithdraw = false, String status = 'PENDING', String display = 'PENDING_APPROVAL'}) {
  return ApprovalDetail.fromJson({
    'id': 'r1',
    'requestNo': 'APR-000042',
    'document': 'sales-orders',
    'documentLabel': 'Sales Order',
    'kind': 'record',
    'recordId': 'so1',
    'href': '/sales-orders/so1',
    'recordNumber': 'SO-000017',
    'summary': 'Acme Traders',
    'amount': '125000.00',
    'requestedByName': 'Priya Shah',
    'departmentName': 'Sales',
    'requestedAt': '2026-11-20T09:30:00.000Z',
    'status': status,
    'displayStatus': display,
    'currentStage': 1,
    'stageCount': 2,
    'waitingFor': 'Reporting Manager (Ravi)',
    'canAct': canAct,
    'canSendBack': canSendBack,
    'canWithdraw': canWithdraw,
    'canResubmit': canResubmit,
    'stages': [
      {'stage': 1, 'approverType': 'REPORTING_MANAGER', 'status': 'PENDING'},
      {'stage': 2, 'approverType': 'USER_GROUP', 'status': 'WAITING'},
    ],
    'details': [
      {'label': 'Customer', 'value': 'Acme Traders'},
    ],
    'stagesDetail': [
      {'stage': 1, 'approverType': 'REPORTING_MANAGER', 'approver': 'Reporting Manager (Ravi)', 'status': 'PENDING'},
      {'stage': 2, 'approverType': 'USER_GROUP', 'approver': 'User Group (Finance)', 'status': 'WAITING', 'limit': '100000.00'},
    ],
    'commentsList': [],
    'rounds': [],
  });
}

Future<void> pump(WidgetTester tester, ApprovalDetail d) async {
  await tester.binding.setSurfaceSize(const Size(400, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(testApi()),
      secureStoreProvider.overrideWithValue(MemoryStore()),
      approvalDetailProvider.overrideWith((ref, id) async => d),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: const ApprovalDetailScreen(id: 'r1')),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the current approver sees Approve, Send back and Reject', (tester) async {
    await pump(tester, detail(canAct: true, canSendBack: true));
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Send back'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.text('APR-000042'), findsWidgets);
    expect(find.text('Stage 2 · User Group (Finance)'), findsOneWidget);
    expect(find.text("What you're approving"), findsOneWidget);
  });

  testWidgets('no Send back when the document does not allow it', (tester) async {
    await pump(tester, detail(canAct: true));
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Send back'), findsNothing);
  });

  testWidgets('someone who is not the current approver gets no decision buttons', (tester) async {
    await pump(tester, detail());
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
  });

  testWidgets('the requester of a sent-back change can resubmit or withdraw', (tester) async {
    await pump(tester, detail(status: 'SENT_BACK', display: 'SENT_BACK', canResubmit: true, canWithdraw: true));
    expect(find.text('Resubmit'), findsOneWidget);
    expect(find.text('Withdraw'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
  });

  testWidgets('approving asks for confirmation first', (tester) async {
    await pump(tester, detail(canAct: true));
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approve APR-000042?'), findsOneWidget);
    expect(find.text('It moves on to stage 2 of 2.'), findsOneWidget);
  });

  testWidgets('rejecting requires a reason', (tester) async {
    await pump(tester, detail(canAct: true));
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    // The sheet's own Reject button.
    await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Write at least 3 characters'), findsOneWidget);
  });
}
