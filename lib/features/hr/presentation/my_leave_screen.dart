import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import 'hr_widgets.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

String leaveDates(LeaveRow l) {
  final from = Dates.parseDay(l.fromDate);
  final to = Dates.parseDay(l.toDate);
  final range = l.fromDate == l.toDate ? Dates.day(from) : '${Dates.dayShort(from)} – ${Dates.day(to)}';
  return '$range · ${formatQty(l.days)} day${l.days == 1 ? '' : 's'}${l.halfDay ? ' (half)' : ''}';
}

class MyLeaveScreen extends ConsumerStatefulWidget {
  const MyLeaveScreen({super.key});

  @override
  ConsumerState<MyLeaveScreen> createState() => _MyLeaveScreenState();
}

class _MyLeaveScreenState extends ConsumerState<MyLeaveScreen> {
  String _status = '';
  final _list = PagedListController();

  Future<void> _withdraw(LeaveRow l) async {
    final ok = await confirmSheet(context, title: 'Withdraw ${l.number}?', message: '${l.leaveType} · ${leaveDates(l)}', confirmLabel: 'Withdraw request', destructive: true);
    if (!ok) return;
    try {
      final msg = await ref.read(hrSelfRepositoryProvider).withdrawLeave(l.id);
      ref.invalidate(selfProfileProvider);
      _list.reload();
      if (mounted) Toast.success(context, msg ?? 'Withdrawn');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrSelfRepositoryProvider);
    final profile = ref.watch(selfProfileProvider).value;
    return Scaffold(
      appBar: const AppTopBar(title: Text('My leave')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final applied = await context.push<bool>('/hr/me/leave/apply');
          if (applied == true) _list.reload();
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(AppIcons.add),
        label: const Text('Apply for leave'),
      ),
      body: PagedListView<LeaveRow>(
        controller: _list,
        queryKey: _status,
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 96),
        header: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: AppSpace.xs),
          if (profile != null) LeaveBalanceStrip(balances: profile.leaveBalances),
          const SizedBox(height: AppSpace.md),
          ChoiceChips<String>(options: const ['', 'PENDING', 'APPROVED', 'REJECTED', 'CANCELLED'], selected: _status, labelOf: (s) => s.isEmpty ? 'All' : statusLabel(s), onSelected: (s) => setState(() => _status = s)),
        ]),
        fetch: (page) => repo.leaves(page: page, status: _status),
        emptyIcon: AppIcons.leave,
        emptyTitle: 'No leave requests',
        emptyMessage: 'Requests you apply for show here with their status.',
        itemBuilder: (context, l) => AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(l.leaveType, style: AppText.bodyStrong)),
              StatusBadge(l.status, dense: true),
            ]),
            const SizedBox(height: 4),
            Text(leaveDates(l), style: AppText.secondary),
            if (l.reason.isNotEmpty) ...[const SizedBox(height: 4), Text(l.reason, style: AppText.caption)],
            if (l.decisionNote.isNotEmpty) ...[const SizedBox(height: 4), Text('Note: ${l.decisionNote}', style: AppText.caption.copyWith(color: AppColors.textSecondary))],
            if (l.status == 'PENDING') ...[
              const SizedBox(height: AppSpace.sm),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _withdraw(l), child: const Text('Withdraw'))),
            ],
          ]),
        ),
      ),
    );
  }
}
