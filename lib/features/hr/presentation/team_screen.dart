import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../../approvals/data/approval_repository.dart';
import '../../ops/self_ops.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import 'my_leave_screen.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Reporting-manager view of direct reports' leave. Only rows the server
/// marks `decidable` get Approve / Reject; a leave approval scheme may hold
/// the decision for the next stage (202), which is reported as such.
class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key});

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends ConsumerState<TeamScreen> {
  String _status = 'PENDING';
  final _list = PagedListController();

  Future<void> _decide(LeaveRow l, String action) async {
    final ok = await noteActionSheet(
      context,
      title: '${action == 'approve' ? 'Approve' : 'Reject'} ${l.employeeName}’s leave',
      message: '${l.leaveType} · ${leaveDates(l)}',
      actionLabel: action == 'approve' ? 'Approve' : 'Reject',
      fieldLabel: action == 'approve' ? 'Note (optional)' : 'Reason',
      minLength: action == 'approve' ? 0 : 3,
      destructive: action == 'reject',
      onSubmit: (note) async {
        final res = await ref.read(hrSelfRepositoryProvider).decideTeamLeave(l.id, action, note);
        if (!mounted) return;
        res.held ? Toast.held(context, res.message) : Toast.success(context, res.message ?? 'Done');
      },
    );
    if (ok) {
      _list.reload();
      ref.invalidate(approvalCountsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrSelfRepositoryProvider);
    return Scaffold(
      appBar: AppTopBar(title: const Text('Team leave'), actions: [
        TextButton(onPressed: () => context.push('/ops/${teamCorrectionsOp.key}'), child: const Text('Corrections')),
      ]),
      body: Column(children: [
        const SizedBox(height: AppSpace.xs),
        ChoiceChips<String>(options: const ['PENDING', 'APPROVED', 'REJECTED', ''], selected: _status, labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s), onSelected: (s) => setState(() => _status = s)),
        Expanded(
          child: PagedListView<LeaveRow>(
            controller: _list,
            queryKey: _status,
            fetch: (page) => repo.teamLeaves(page: page, status: _status),
            emptyIcon: AppIcons.team,
            emptyTitle: _status == 'PENDING' ? 'Nothing to review' : 'No requests',
            emptyMessage: _status == 'PENDING' ? 'Leave requests from your direct reports show here.' : null,
            itemBuilder: (context, l) => AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Avatar(l.employeeName, size: 36),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.employeeName, style: AppText.bodyStrong),
                      Text([l.employeeCode, l.department].where((s) => s.isNotEmpty).join(' · '), style: AppText.caption),
                    ]),
                  ),
                  StatusBadge(l.status, dense: true),
                ]),
                const SizedBox(height: AppSpace.md),
                Text(l.leaveType, style: AppText.body),
                Text(leaveDates(l), style: AppText.secondary),
                if (l.reason.isNotEmpty) ...[const SizedBox(height: 4), Text('“${l.reason}”', style: AppText.caption)],
                if (l.status == 'PENDING' && l.decidable) ...[
                  const SizedBox(height: AppSpace.md),
                  Row(children: [
                    Expanded(child: AppButton.secondary(label: 'Reject', compact: true, onPressed: () => _decide(l, 'reject'))),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: AppButton(label: 'Approve', compact: true, onPressed: () => _decide(l, 'approve'))),
                  ]),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
