import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routing/links.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/approval_models.dart';
import '../data/approval_repository.dart';
import 'widgets/approval_widgets.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Everything an approver needs to decide, and the decision itself.
///
/// The action bar only offers what the server's flags allow (`canAct`,
/// `canSendBack`, `canWithdraw`, `canResubmit`). The server re-checks on
/// submit: a request someone else just decided returns APPROVAL_CONFLICT or
/// APPROVAL_CLOSED, which is shown and the screen reloads.
class ApprovalDetailScreen extends ConsumerStatefulWidget {
  const ApprovalDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ApprovalDetailScreen> createState() => _ApprovalDetailScreenState();
}

class _ApprovalDetailScreenState extends ConsumerState<ApprovalDetailScreen> {
  bool _changed = false;
  bool _approving = false;
  final _comment = TextEditingController();
  bool _posting = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  ApprovalRepository get _repo => ref.read(approvalRepositoryProvider);

  void _refresh() {
    ref.invalidate(approvalDetailProvider(widget.id));
    ref.invalidate(approvalCountsProvider);
  }

  void _done(String? message, {bool held = false}) {
    _changed = true;
    _refresh();
    if (!mounted) return;
    held ? Toast.held(context, message) : Toast.success(context, message ?? 'Done');
  }

  void _failed(Object e) {
    if (!mounted) return;
    Toast.error(context, e);
    // Someone else may have decided meanwhile: show the current state.
    if (e is ApiException && (e.code == 'APPROVAL_CONFLICT' || e.code == 'APPROVAL_CLOSED' || e.code == 'APPROVAL_NOT_YOURS')) _refresh();
  }

  Future<void> _approve(ApprovalRequest r) async {
    final ok = await confirmSheet(
      context,
      title: 'Approve ${r.reference}?',
      message: r.stageCount > 1 && r.currentStage < r.stageCount
          ? 'It moves on to stage ${r.currentStage + 1} of ${r.stageCount}.'
          : r.kind == 'action'
          ? 'This is the final approval: the change is applied right away.'
          : 'This is the final approval.',
      confirmLabel: 'Approve',
    );
    if (!ok) return;
    setState(() => _approving = true);
    try {
      _done(await _repo.decide(r.id, 'approve', ''));
    } catch (e) {
      _failed(e);
    } finally {
      if (mounted) setState(() => _approving = false);
    }
  }

  Future<void> _withNote(
    ApprovalRequest r, {
    required String action,
    required String title,
    required String label,
    required String field,
    String? message,
    int min = 3,
    bool destructive = false,
  }) async {
    final ok = await noteActionSheet(
      context,
      title: title,
      message: message,
      actionLabel: label,
      fieldLabel: field,
      minLength: min,
      destructive: destructive,
      onSubmit: (note) async {
        final msg = switch (action) {
          'resubmit' => await _repo.resubmit(r.id, note),
          'withdraw' => await _repo.withdraw(r.id, note),
          _ => await _repo.decide(r.id, action, note),
        };
        _changed = true;
        if (mounted) Toast.success(context, msg ?? 'Done');
      },
    );
    if (ok) _refresh();
  }

  Future<void> _postComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    setState(() => _posting = true);
    try {
      await _repo.comment(widget.id, text);
      _comment.clear();
      if (mounted) FocusScope.of(context).unfocus();
      _refresh();
    } catch (e) {
      _failed(e);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(approvalDetailProvider(widget.id));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppTopBar(title: Text(async.value?.request.reference ?? 'Approval')),
        body: AsyncView<ApprovalDetail>(
          value: async,
          onRetry: _refresh,
          builder: (d) => RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
              children: [
                _header(d.request),
                const SizedBox(height: AppSpace.md),
                _info(d),
                if (d.details.isNotEmpty) ...[const SizedBox(height: AppSpace.md), _details(d)],
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  title: 'Approval timeline',
                  children: [
                    const SizedBox(height: AppSpace.xs),
                    ApprovalTimeline(stages: d.stages, submittedBy: d.request.requestedByName, submittedAt: d.request.requestedAt),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                _comments(d),
                if (d.rounds.length > 1) ...[const SizedBox(height: AppSpace.md), _rounds(d)],
              ],
            ),
          ),
        ),
        bottomNavigationBar: async.value == null ? null : _actions(async.value!.request),
      ),
    );
  }

  Widget _header(ApprovalRequest r) {
    final route = appRouteForWebHref(r.href);
    final who = r.requestedByName;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Avatar(who.isEmpty ? r.documentLabel : who, size: 44),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.documentLabel.toUpperCase(), style: AppText.overline),
                      const SizedBox(height: 2),
                      Text([if (who.isNotEmpty) who, if (r.departmentName.isNotEmpty) r.departmentName].join(' · '), style: AppText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                ApprovalStatusBadge(r.displayStatus),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 0),
            child: Text(r.summary.isNotEmpty ? r.summary : r.recordNumber, style: AppText.title),
          ),
          if (r.amount != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Amount', style: AppText.label),
                  const SizedBox(height: 2),
                  Text(Money.format(r.amount), style: AppText.hero),
                ],
              ),
            ),
          if (r.closedReason.isNotEmpty || r.resultSummary.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
              child: Text(r.resultSummary.isNotEmpty ? r.resultSummary : r.closedReason, style: AppText.secondary),
            ),
          const SizedBox(height: AppSpace.lg),
          if ((r.isPending && r.stageCount > 0) || route != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.lg),
              decoration: const BoxDecoration(
                color: AppColors.surfaceMuted,
                border: Border(top: BorderSide(color: AppColors.divider)),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.isPending && r.stageCount > 0) StageProgress(request: r),
                  if (r.isPending && r.stageCount > 0 && route != null) const SizedBox(height: AppSpace.md),
                  if (route != null) AppButton.secondary(label: 'View ${r.documentLabel.toLowerCase()}', icon: AppIcons.openExternal, compact: true, onPressed: () => context.push(route)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _info(ApprovalDetail d) {
    final r = d.request;
    return SectionCard(
      title: 'Request',
      children: [
        KeyValueRow('Request no.', r.requestNo.isNotEmpty ? r.requestNo : '—'),
        KeyValueRow('Document', r.documentLabel),
        if (r.recordNumber.isNotEmpty && r.recordNumber != r.requestNo) KeyValueRow('Record', r.recordNumber),
        KeyValueRow('Requested by', r.requestedByName),
        if (r.departmentName.isNotEmpty) KeyValueRow('Department', r.departmentName),
        KeyValueRow('Submitted', Dates.dayTime(r.requestedAt)),
        if (r.isPending) KeyValueRow('Current stage', '${r.currentStage} of ${r.stageCount}'),
        if (r.isPending && r.waitingFor.isNotEmpty) KeyValueRow('Waiting for', r.waitingFor),
        if (r.decidedAt != null) KeyValueRow('Decided', Dates.dayTime(r.decidedAt)),
        if (d.trigger.isNotEmpty) KeyValueRow('Approval step', d.trigger),
      ],
    );
  }

  Widget _details(ApprovalDetail d) => SectionCard(title: "What you're approving", children: [for (final (label, value) in d.details) KeyValueRow(label, value)]);

  Widget _comments(ApprovalDetail d) {
    return SectionCard(
      title: 'Comments (${d.comments.length})',
      children: [
        if (d.comments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Text('No comments yet.', style: AppText.secondary),
          )
        else
          for (final c in d.comments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Avatar(c.name.isEmpty ? '?' : c.name, size: 30),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                c.name.isEmpty ? 'Someone' : c.name,
                                style: AppText.label.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (c.kind != 'COMMENT') ...[const SizedBox(width: 6), StatusBadge(c.kind, dense: true)],
                            const Spacer(),
                            Text(Dates.relative(c.at), style: AppText.caption),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(c.text, style: AppText.body),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: AppSpace.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _comment,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                style: AppText.body,
                decoration: const InputDecoration(hintText: 'Add a comment', counterText: ''),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            IconButton.filled(
              tooltip: 'Post comment',
              onPressed: _posting ? null : _postComment,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
                minimumSize: const Size(44, 44),
              ),
              icon: _posting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(AppIcons.send, size: 18),
            ),
          ],
        ),
      ],
    );
  }

  Widget _rounds(ApprovalDetail d) {
    final earlier = d.rounds.where((r) => r.id != d.request.id).toList();
    return SectionCard(
      title: 'Earlier rounds (${earlier.length})',
      children: [
        for (final r in earlier)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(r.requestNo.isNotEmpty ? r.requestNo : 'Round', style: AppText.bodyStrong)),
                    ApprovalStatusBadge(r.displayStatus, dense: true),
                  ],
                ),
                const SizedBox(height: 2),
                Text([r.requestedByName, Dates.dayTime(r.requestedAt), if (r.closedReason.isNotEmpty) r.closedReason].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                for (final s in r.stages.where((s) => s.decidedByName.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Stage ${s.stage}: ${ApprovalStatus.label(s.status)} by ${s.decidedByName}${s.note.isNotEmpty ? ' · “${s.note}”' : ''}', style: AppText.caption),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget? _actions(ApprovalRequest r) {
    final buttons = <Widget>[];
    if (r.canAct) {
      buttons.add(
        Expanded(
          child: AppButton.secondary(
            label: 'Reject',
            onPressed: () => _withNote(r, action: 'reject', title: 'Reject ${r.reference}', label: 'Reject', field: 'Reason', message: 'The requester will see your reason.', destructive: true),
          ),
        ),
      );
      if (r.canSendBack) {
        buttons.add(const SizedBox(width: AppSpace.sm));
        buttons.add(
          Expanded(
            child: AppButton.secondary(
              label: 'Send back',
              onPressed: () => _withNote(
                r,
                action: 'send-back',
                title: 'Send back ${r.reference}',
                label: 'Send back',
                field: 'What needs correcting',
                message: 'The requester corrects it and resubmits; approval then starts again from stage 1.',
              ),
            ),
          ),
        );
      }
      buttons.add(const SizedBox(width: AppSpace.sm));
      buttons.add(
        Expanded(
          child: AppButton(label: 'Approve', loading: _approving, onPressed: () => _approve(r)),
        ),
      );
    } else if (r.canResubmit || r.canWithdraw) {
      if (r.canWithdraw) {
        buttons.add(
          Expanded(
            child: AppButton.secondary(
              label: 'Withdraw',
              onPressed: () =>
                  _withNote(r, action: 'withdraw', title: 'Withdraw ${r.reference}', label: 'Withdraw request', field: 'Note', min: 0, message: 'Nothing will be applied.', destructive: true),
            ),
          ),
        );
      }
      if (r.canResubmit) {
        if (buttons.isNotEmpty) buttons.add(const SizedBox(width: AppSpace.sm));
        buttons.add(
          Expanded(
            child: AppButton(
              label: 'Resubmit',
              onPressed: () => _withNote(
                r,
                action: 'resubmit',
                title: 'Resubmit ${r.reference}',
                label: 'Resubmit',
                field: 'Note for the approvers',
                min: 0,
                message: 'It is sent again as it was. Approval starts from stage 1.',
              ),
            ),
          ),
        );
      }
    }
    if (buttons.isEmpty) return null;
    return ActionBar(child: Row(children: buttons));
  }
}
