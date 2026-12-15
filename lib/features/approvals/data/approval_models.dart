import '../../../core/utils/json.dart';

/// Display statuses from `APPROVAL_DISPLAY_STATUSES` (src/lib/approvals/catalog.ts).
abstract final class ApprovalStatus {
  static const pendingApproval = 'PENDING_APPROVAL';
  static const partiallyApproved = 'PARTIALLY_APPROVED';
  static const approved = 'APPROVED';
  static const rejected = 'REJECTED';
  static const sentBack = 'SENT_BACK';
  static const cancelled = 'CANCELLED';

  static String label(String s) => switch (s) {
        pendingApproval => 'Pending approval',
        partiallyApproved => 'Partially approved',
        approved => 'Approved',
        rejected => 'Rejected',
        sentBack => 'Sent back',
        cancelled => 'Cancelled',
        'PENDING' => 'Pending',
        'SKIPPED' => 'Skipped',
        'WAITING' => 'Waiting',
        _ => s,
      };
}

/// Queue scopes accepted by `GET /api/approvals/queue` (QUEUE_SCOPES).
enum ApprovalScope {
  mine('mine', 'Waiting for me'),
  raised('raised', 'Raised by me'),
  approved('approved', 'Approved by me'),
  rejected('rejected', 'Rejected / sent back'),
  history('history', 'My decisions'),
  all('all', 'All requests');

  const ApprovalScope(this.key, this.label);
  final String key;
  final String label;

  static ApprovalScope? byKey(String? key) {
    for (final s in values) {
      if (s.key == key) return s;
    }
    return null;
  }
}

/// One stage of a request (`stageOut` / the row's `stages`).
class ApprovalStage {
  const ApprovalStage({
    required this.stage,
    required this.approverType,
    required this.approver,
    required this.status,
    required this.decidedByName,
    required this.decidedAt,
    required this.note,
    required this.skippedReason,
    required this.escalatedReason,
    required this.override,
    required this.limit,
  });

  final int stage;
  final String approverType;

  /// "Reporting Manager (Asha Mehta)", "User Group (Finance)", ...
  final String approver;
  final String status;
  final String decidedByName;
  final DateTime? decidedAt;
  final String note;
  final String skippedReason;
  final String escalatedReason;
  final bool override;

  /// "Only if amount exceeds" threshold, as a decimal string.
  final String? limit;

  factory ApprovalStage.fromJson(Json j) => ApprovalStage(
        stage: j.integer('stage'),
        approverType: j.str('approverType'),
        approver: j.str('approver', _approverTypeLabel(j.str('approverType'))),
        status: j.str('status'),
        decidedByName: j.str('decidedByName'),
        decidedAt: j.date('decidedAt'),
        note: j.str('note'),
        skippedReason: j.str('skippedReason'),
        escalatedReason: j.str('escalatedReason'),
        override: j.boolean('override'),
        limit: j.moneyOrNull('limit'),
      );

  /// APPROVER_TYPE_LABELS in src/lib/approvals/catalog.ts.
  static String _approverTypeLabel(String t) => switch (t) {
        'REPORTING_MANAGER' => 'Reporting Manager',
        'DEPARTMENT_HEAD' => 'Department Head',
        'SPECIFIC_USER' => 'Specific User',
        'USER_GROUP' => 'User Group',
        'DESIGNATED_ROLE' => 'Designated Role',
        _ => t,
      };
}

class ApprovalComment {
  const ApprovalComment({required this.name, required this.text, required this.stage, required this.kind, required this.at});
  final String name;
  final String text;
  final int stage;

  /// COMMENT, or a decision/resubmission note recorded by the engine.
  final String kind;
  final DateTime? at;

  factory ApprovalComment.fromJson(Json j) => ApprovalComment(name: j.str('name'), text: j.str('text'), stage: j.integer('stage'), kind: j.str('kind', 'COMMENT'), at: j.date('at'));
}

class ApprovalRound {
  const ApprovalRound({required this.id, required this.requestNo, required this.status, required this.displayStatus, required this.closedReason, required this.requestedByName, required this.requestedAt, required this.amount, required this.summary, required this.stages});
  final String id;
  final String requestNo;
  final String status;
  final String displayStatus;
  final String closedReason;
  final String requestedByName;
  final DateTime? requestedAt;
  final String? amount;
  final String summary;
  final List<ApprovalStage> stages;

  factory ApprovalRound.fromJson(Json j) => ApprovalRound(
        id: j.str('id'),
        requestNo: j.str('requestNo'),
        status: j.str('status'),
        displayStatus: j.str('displayStatus', j.str('status')),
        closedReason: j.str('closedReason'),
        requestedByName: j.str('requestedByName'),
        requestedAt: j.date('requestedAt'),
        amount: j.moneyOrNull('amount'),
        summary: j.str('summary'),
        stages: j.list('stages').map(ApprovalStage.fromJson).toList(),
      );
}

/// A row of the approval queue (`rowOut` in src/lib/approvals/service.ts).
/// Every "may I?" flag comes from the server; the app never derives them.
class ApprovalRequest {
  const ApprovalRequest({
    required this.id,
    required this.requestNo,
    required this.document,
    required this.documentLabel,
    required this.group,
    required this.module,
    required this.kind,
    required this.recordId,
    required this.href,
    required this.recordNumber,
    required this.summary,
    required this.amount,
    required this.requestedByName,
    required this.departmentName,
    required this.requestedAt,
    required this.decidedAt,
    required this.status,
    required this.displayStatus,
    required this.currentStage,
    required this.stageCount,
    required this.waitingFor,
    required this.canAct,
    required this.canSendBack,
    required this.canWithdraw,
    required this.canResubmit,
    required this.closedReason,
    required this.resultSummary,
    required this.commentCount,
    required this.stages,
  });

  final String id;
  final String requestNo;
  final String document;
  final String documentLabel;
  final String group;
  final String module;

  /// `record` (the module's record waits in its pending state) or `action`
  /// (maker–checker: the change runs only after the last approval).
  final String kind;
  final String recordId;
  final String href;
  final String recordNumber;
  final String summary;
  final String? amount;
  final String requestedByName;
  final String departmentName;
  final DateTime? requestedAt;
  final DateTime? decidedAt;
  final String status;
  final String displayStatus;
  final int currentStage;
  final int stageCount;
  final String waitingFor;
  final bool canAct;
  final bool canSendBack;
  final bool canWithdraw;
  final bool canResubmit;
  final String closedReason;
  final String resultSummary;
  final int commentCount;
  final List<ApprovalStage> stages;

  bool get isPending => status == 'PENDING';
  String get reference => requestNo.isNotEmpty ? requestNo : recordNumber;

  factory ApprovalRequest.fromJson(Json j) => ApprovalRequest(
        id: j.str('id'),
        requestNo: j.str('requestNo'),
        document: j.str('document'),
        documentLabel: j.str('documentLabel'),
        group: j.str('group'),
        module: j.str('module'),
        kind: j.str('kind', 'record'),
        recordId: j.str('recordId'),
        href: j.str('href'),
        recordNumber: j.str('recordNumber'),
        summary: j.str('summary'),
        amount: j.moneyOrNull('amount'),
        requestedByName: j.str('requestedByName'),
        departmentName: j.str('departmentName'),
        requestedAt: j.date('requestedAt'),
        decidedAt: j.date('decidedAt'),
        status: j.str('status'),
        displayStatus: j.str('displayStatus', j.str('status')),
        currentStage: j.integer('currentStage'),
        stageCount: j.integer('stageCount'),
        waitingFor: j.str('waitingFor'),
        canAct: j.boolean('canAct'),
        canSendBack: j.boolean('canSendBack'),
        canWithdraw: j.boolean('canWithdraw'),
        canResubmit: j.boolean('canResubmit'),
        closedReason: j.str('closedReason'),
        resultSummary: j.str('resultSummary'),
        commentCount: j['comments'] is int ? j.integer('comments') : j.list('comments').length,
        stages: j.list('stages').map(ApprovalStage.fromJson).toList(),
      );
}

/// `GET /api/approvals/:id`: the row plus what the approver signs off.
class ApprovalDetail {
  const ApprovalDetail({required this.request, required this.trigger, required this.details, required this.stages, required this.comments, required this.rounds});
  final ApprovalRequest request;
  final String trigger;
  final List<(String, String)> details;
  final List<ApprovalStage> stages;
  final List<ApprovalComment> comments;
  final List<ApprovalRound> rounds;

  factory ApprovalDetail.fromJson(Json j) => ApprovalDetail(
        request: ApprovalRequest.fromJson(j),
        trigger: j.str('trigger'),
        details: j.list('details').map((d) => (d.str('label'), d.str('value'))).toList(),
        stages: j.list('stagesDetail').map(ApprovalStage.fromJson).toList(),
        comments: j.list('commentsList').map(ApprovalComment.fromJson).toList(),
        rounds: j.list('rounds').map(ApprovalRound.fromJson).toList(),
      );
}

class ApprovalCounts {
  const ApprovalCounts({required this.mine, required this.sentBack, required this.raisedOpen});
  final int mine;
  final int sentBack;
  final int raisedOpen;
  static const zero = ApprovalCounts(mine: 0, sentBack: 0, raisedOpen: 0);

  factory ApprovalCounts.fromJson(Json j) => ApprovalCounts(mine: j.integer('mine'), sentBack: j.integer('sentBack'), raisedOpen: j.integer('raisedOpen'));
}
