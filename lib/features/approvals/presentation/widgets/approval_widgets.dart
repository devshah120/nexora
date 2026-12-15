import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/cards.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/approval_models.dart';
import '../../../../core/theme/app_icons.dart';

Tone approvalTone(String displayStatus) => switch (displayStatus) {
      ApprovalStatus.approved => Tone.success,
      ApprovalStatus.rejected || ApprovalStatus.cancelled => Tone.danger,
      ApprovalStatus.sentBack => Tone.warning,
      ApprovalStatus.partiallyApproved => Tone.info,
      _ => Tone.warning,
    };

class ApprovalStatusBadge extends StatelessWidget {
  const ApprovalStatusBadge(this.displayStatus, {super.key, this.dense = false});
  final String displayStatus;
  final bool dense;

  @override
  Widget build(BuildContext context) =>
      StatusBadge(displayStatus, label: ApprovalStatus.label(displayStatus), tone: approvalTone(displayStatus), dense: dense);
}

/// Queue row: what it is, who asked, how far it has got.
class ApprovalCard extends StatelessWidget {
  const ApprovalCard({super.key, required this.request, required this.onTap});
  final ApprovalRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    return AppCard(
      onTap: onTap,
      borderColor: r.canAct ? AppColors.primaryBorder : null,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(r.requestedByName.isEmpty ? r.documentLabel : r.requestedByName, size: 38),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${r.documentLabel} · ${r.reference}', style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: AppSpace.sm),
                Flexible(child: ApprovalStatusBadge(r.displayStatus, dense: true)),
              ]),
              const SizedBox(height: 4),
              Text(r.summary.isNotEmpty ? r.summary : r.recordNumber, style: AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                [r.requestedByName, if (r.departmentName.isNotEmpty) r.departmentName, Dates.relative(r.requestedAt)].where((s) => s.isNotEmpty).join(' · '),
                style: AppText.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        Row(children: [
          if (r.stageCount > 0) Expanded(child: StageProgress(request: r)) else const Spacer(),
          if (r.amount != null) ...[const SizedBox(width: AppSpace.md), Text(Money.format(r.amount), style: AppText.figureSmall)],
        ]),
        if (r.canAct) ...[
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              const Icon(AppIcons.approvals, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(child: Text('Needs your decision', style: AppText.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600))),
              const Icon(AppIcons.chevronRight, size: 18, color: AppColors.primary),
            ]),
          ),
        ] else if (r.canResubmit) ...[
          const SizedBox(height: AppSpace.md),
          Row(children: [
            const Icon(AppIcons.undo, size: 15, color: AppColors.warning),
            const SizedBox(width: 6),
            Expanded(child: Text('Sent back to you: correct and resubmit, or withdraw.', style: AppText.caption.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600))),
          ]),
        ],
      ]),
    );
  }
}

/// Segmented bar: one segment per stage, coloured by its outcome.
class StageProgress extends StatelessWidget {
  const StageProgress({super.key, required this.request});
  final ApprovalRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final stages = r.stages;
    Color colorFor(ApprovalStage s) => switch (s.status) {
          'APPROVED' => AppColors.success,
          'REJECTED' => AppColors.danger,
          'SENT_BACK' => AppColors.warning,
          'PENDING' => AppColors.primary,
          'SKIPPED' => AppColors.borderStrong,
          _ => AppColors.border,
        };
    final label = r.isPending
        ? 'Stage ${r.currentStage} of ${r.stageCount}${r.waitingFor.isNotEmpty ? ' · ${r.waitingFor}' : ''}'
        : (r.decidedAt != null ? '${ApprovalStatus.label(r.displayStatus)} ${Dates.relative(r.decidedAt)}' : '${r.stageCount} stage${r.stageCount == 1 ? '' : 's'}');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var i = 0; i < stages.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(child: Container(height: 4, decoration: BoxDecoration(color: colorFor(stages[i]), borderRadius: BorderRadius.circular(2)))),
        ],
      ]),
      const SizedBox(height: 6),
      Text(label, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
    ]);
  }
}

/// Vertical timeline of stages with each decision, note and reason.
class ApprovalTimeline extends StatelessWidget {
  const ApprovalTimeline({super.key, required this.stages, required this.submittedBy, required this.submittedAt});
  final List<ApprovalStage> stages;
  final String submittedBy;
  final DateTime? submittedAt;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      _TimelineItem(
        icon: AppIcons.upload,
        color: AppColors.textSecondary,
        title: 'Submitted',
        subtitle: [submittedBy, Dates.dayTime(submittedAt)].where((s) => s.isNotEmpty && s != '—').join(' · '),
        isLast: stages.isEmpty,
      ),
      for (var i = 0; i < stages.length; i++) _stage(stages[i], i == stages.length - 1),
    ];
    return Column(children: items);
  }

  Widget _stage(ApprovalStage s, bool last) {
    final (icon, color) = switch (s.status) {
      'APPROVED' => (AppIcons.check, AppColors.success),
      'REJECTED' => (AppIcons.close, AppColors.danger),
      'SENT_BACK' => (AppIcons.undo, AppColors.warning),
      'PENDING' => (AppIcons.hourglass, AppColors.primary),
      'SKIPPED' => (AppIcons.redo, AppColors.textTertiary),
      _ => (AppIcons.more, AppColors.textTertiary),
    };
    final decided = s.decidedByName.isNotEmpty;
    final lines = <String>[
      if (decided) '${ApprovalStatus.label(s.status)} by ${s.decidedByName}${s.override ? ' (owner override)' : ''} · ${Dates.dayTime(s.decidedAt)}',
      if (!decided && s.status == 'PENDING') 'Waiting for a decision',
      if (!decided && s.status == 'WAITING') 'Starts after the previous stage',
      if (s.limit != null) 'Only if amount exceeds ${Money.format(s.limit)}',
      if (s.skippedReason.isNotEmpty) s.skippedReason,
      if (s.escalatedReason.isNotEmpty) s.escalatedReason,
    ];
    return _TimelineItem(
      icon: icon,
      color: color,
      active: s.status == 'PENDING',
      title: 'Stage ${s.stage} · ${s.approver}',
      subtitle: lines.join('\n'),
      note: s.note,
      isLast: last,
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({required this.icon, required this.color, required this.title, required this.subtitle, required this.isLast, this.note = '', this.active = false});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String note;
  final bool isLast;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 30,
          child: Column(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: active ? AppColors.primarySoft : color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(color: active ? AppColors.primary : color.withValues(alpha: 0.35), width: active ? 1.5 : 1),
              ),
              child: Icon(icon, size: 14, color: color),
            ),
            if (!isLast) Expanded(child: Container(width: 1.5, margin: const EdgeInsets.symmetric(vertical: 3), color: AppColors.divider)),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpace.lg, top: 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.bodyStrong),
              if (subtitle.isNotEmpty) ...[const SizedBox(height: 2), Text(subtitle, style: AppText.caption.copyWith(height: 1.45))],
              if (note.isNotEmpty) ...[
                const SizedBox(height: AppSpace.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: AppColors.border)),
                  child: Text('“$note”', style: AppText.secondary),
                ),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
