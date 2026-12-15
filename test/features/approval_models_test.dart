import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/approvals/data/approval_models.dart';

void main() {
  // Shape of `requestDetail()` in src/lib/approvals/service.ts.
  final detailJson = <String, dynamic>{
    'id': 'r1',
    'requestNo': 'APR-000042',
    'document': 'sales-orders',
    'documentLabel': 'Sales Order',
    'group': 'ERP',
    'module': 'Sales',
    'kind': 'record',
    'recordId': 'so1',
    'href': '/sales-orders/so1',
    'recordNumber': 'SO-2026-2027-000017',
    'summary': 'Acme Traders · 12 lines',
    'amount': '125000.00',
    'requestedByName': 'Priya Shah',
    'departmentName': 'Sales',
    'requestedAt': '2026-11-20T09:30:00.000Z',
    'decidedAt': null,
    'status': 'PENDING',
    'displayStatus': 'PARTIALLY_APPROVED',
    'currentStage': 2,
    'stageCount': 3,
    'waitingFor': 'User Group (Finance)',
    'canAct': true,
    'canSendBack': true,
    'canWithdraw': false,
    'canResubmit': false,
    'closedReason': '',
    'resultSummary': '',
    'comments': 1,
    'stages': [
      {'stage': 1, 'approverType': 'REPORTING_MANAGER', 'status': 'APPROVED', 'decidedByName': 'Ravi', 'decidedAt': '2026-11-20T10:00:00.000Z', 'note': 'ok', 'skippedReason': '', 'escalatedReason': '', 'override': false},
      {'stage': 2, 'approverType': 'USER_GROUP', 'status': 'PENDING', 'decidedByName': '', 'decidedAt': null, 'note': '', 'skippedReason': '', 'escalatedReason': '', 'override': false},
      {'stage': 3, 'approverType': 'DESIGNATED_ROLE', 'status': 'WAITING', 'decidedByName': '', 'decidedAt': null, 'note': '', 'skippedReason': '', 'escalatedReason': '', 'override': false},
    ],
    'trigger': 'Approve & confirm',
    'details': [
      {'label': 'Customer', 'value': 'Acme Traders'},
      {'label': 'Grand total', 'value': '₹1,25,000.00'},
    ],
    'stagesDetail': [
      {'stage': 1, 'approverType': 'REPORTING_MANAGER', 'approver': 'Reporting Manager (Ravi)', 'limit': null, 'status': 'APPROVED', 'decidedByName': 'Ravi', 'note': 'ok', 'skippedReason': '', 'escalatedReason': '', 'override': false},
      {'stage': 2, 'approverType': 'USER_GROUP', 'approver': 'User Group (Finance)', 'limit': '100000.00', 'status': 'PENDING', 'decidedByName': '', 'note': '', 'skippedReason': '', 'escalatedReason': '', 'override': false},
    ],
    'commentsList': [
      {'name': 'Ravi', 'text': 'Please check the discount', 'stage': 1, 'kind': 'COMMENT', 'at': '2026-11-20T10:01:00.000Z'},
    ],
    'rounds': [
      {'id': 'r1', 'requestNo': 'APR-000042', 'status': 'PENDING', 'displayStatus': 'PARTIALLY_APPROVED', 'closedReason': '', 'requestedByName': 'Priya Shah', 'amount': '125000.00', 'summary': '', 'stages': []},
      {'id': 'r0', 'requestNo': 'APR-000031', 'status': 'SENT_BACK', 'displayStatus': 'SENT_BACK', 'closedReason': 'Resubmitted', 'requestedByName': 'Priya Shah', 'amount': '130000.00', 'summary': '', 'stages': []},
    ],
  };

  test('parses the full request detail', () {
    final d = ApprovalDetail.fromJson(detailJson);
    expect(d.request.reference, 'APR-000042');
    expect(d.request.amount, '125000.00');
    expect(d.request.canAct, isTrue);
    expect(d.request.canSendBack, isTrue);
    expect(d.request.isPending, isTrue);
    expect(d.request.commentCount, 1);
    expect(d.request.stages.map((s) => s.status), ['APPROVED', 'PENDING', 'WAITING']);
    expect(d.stages[1].approver, 'User Group (Finance)');
    expect(d.stages[1].limit, '100000.00');
    expect(d.details.first, ('Customer', 'Acme Traders'));
    expect(d.comments.single.text, 'Please check the discount');
    expect(d.rounds.length, 2);
    expect(d.trigger, 'Approve & confirm');
  });

  test('approver type labels match APPROVER_TYPE_LABELS when no name is given', () {
    final s = ApprovalStage.fromJson({'stage': 3, 'approverType': 'DESIGNATED_ROLE', 'status': 'WAITING'});
    expect(s.approver, 'Designated Role');
  });

  test('display status labels', () {
    expect(ApprovalStatus.label('PENDING_APPROVAL'), 'Pending approval');
    expect(ApprovalStatus.label('PARTIALLY_APPROVED'), 'Partially approved');
    expect(ApprovalStatus.label('SENT_BACK'), 'Sent back');
  });

  test('a row without optional fields still parses', () {
    final r = ApprovalRequest.fromJson({'id': 'x', 'status': 'APPROVED', 'recordNumber': 'INV-1'});
    expect(r.reference, 'INV-1');
    expect(r.canAct, isFalse);
    expect(r.amount, isNull);
    expect(r.displayStatus, 'APPROVED');
  });
}
