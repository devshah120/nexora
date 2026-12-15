import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../data/approval_models.dart';
import '../data/approval_repository.dart';
import 'widgets/approval_widgets.dart';
import '../../../core/theme/app_icons.dart';

/// Approval Management: what waits for me, what I raised, what I decided.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key, this.initialScope});
  final String? initialScope;

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  late ApprovalScope _scope = ApprovalScope.byKey(widget.initialScope) ?? ApprovalScope.mine;
  // "?scope=raised" comes from Home's "sent back to you" banner.
  late String _status = widget.initialScope == ApprovalScope.raised.key ? ApprovalStatus.sentBack : '';
  String _query = '';
  final _list = PagedListController();

  static const _statuses = ['', 'PENDING', ApprovalStatus.partiallyApproved, ApprovalStatus.approved, ApprovalStatus.rejected, ApprovalStatus.sentBack, ApprovalStatus.cancelled];

  /// The tab stays alive in the shell; a new `?scope=` link (e.g. from Home's
  /// "sent back to you") must still switch the queue.
  @override
  void didUpdateWidget(covariant ApprovalsScreen old) {
    super.didUpdateWidget(old);
    final next = ApprovalScope.byKey(widget.initialScope);
    if (widget.initialScope != old.initialScope && next != null) {
      _scope = next;
      _status = next == ApprovalScope.raised ? ApprovalStatus.sentBack : '';
    }
  }

  void _setScope(ApprovalScope s, {String status = ''}) => setState(() {
    _scope = s;
    _status = status;
  });

  Future<void> _open(ApprovalRequest r) async {
    final changed = await context.push<bool>('/approvals/request/${r.id}');
    if (changed == true) {
      _list.reload();
      ref.invalidate(approvalCountsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    final scopes = [
      for (final s in ApprovalScope.values)
        if (s != ApprovalScope.all || access.can('approvals.view')) s,
    ];
    final counts = ref.watch(approvalCountsProvider).value ?? ApprovalCounts.zero;
    final repo = ref.watch(approvalRepositoryProvider);

    final waiting = counts.mine;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageTitle(
              'Approvals',
              subtitle: waiting == 0 ? 'Nothing is waiting for your decision' : '$waiting ${waiting == 1 ? 'request needs' : 'requests need'} your decision',
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, AppSpace.lg),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.md),
              // Equal heights even when one label wraps to two lines.
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _CountTile(
                        label: 'Waiting for you',
                        icon: AppIcons.approvals,
                        count: counts.mine,
                        color: AppColors.primary,
                        selected: _scope == ApprovalScope.mine,
                        onTap: () => _setScope(ApprovalScope.mine),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _CountTile(
                        label: 'Sent back to you',
                        icon: AppIcons.undo,
                        count: counts.sentBack,
                        color: AppColors.warning,
                        selected: _scope == ApprovalScope.raised && _status == ApprovalStatus.sentBack,
                        onTap: () => _setScope(ApprovalScope.raised, status: ApprovalStatus.sentBack),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _CountTile(
                        label: 'Your open requests',
                        icon: AppIcons.hourglass,
                        count: counts.raisedOpen,
                        color: AppColors.info,
                        selected: _scope == ApprovalScope.raised && _status == 'PENDING',
                        onTap: () => _setScope(ApprovalScope.raised, status: 'PENDING'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ChoiceChips<ApprovalScope>(options: scopes, selected: _scope, labelOf: (s) => s.label, onSelected: (s) => _setScope(s)),
            if (_scope != ApprovalScope.mine) ...[
              const SizedBox(height: AppSpace.sm),
              ChoiceChips<String>(options: _statuses, selected: _status, labelOf: (s) => s.isEmpty ? 'Any status' : ApprovalStatus.label(s), onSelected: (s) => setState(() => _status = s)),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.md, AppSpace.gutter, 0),
              child: SearchField(hint: 'Request no., document, person', onChanged: (q) => setState(() => _query = q)),
            ),
            Expanded(
              child: PagedListView<ApprovalRequest>(
                controller: _list,
                queryKey: (_scope, _status, _query),
                fetch: (page) => repo.queue(scope: _scope, status: _status, query: _query, page: page),
                itemBuilder: (context, r) => ApprovalCard(request: r, onTap: () => _open(r)),
                emptyIcon: _scope == ApprovalScope.mine ? AppIcons.done : AppIcons.inbox,
                emptyTitle: _scope == ApprovalScope.mine ? "You're all caught up" : 'No requests',
                emptyMessage: _scope == ApprovalScope.mine ? 'Nothing is waiting for your approval.' : 'Nothing matches these filters.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.label, required this.icon, required this.count, required this.color, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.base);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $count',
      excludeSemantics: true,
      child: Pressable(
        child: AnimatedContainer(
          duration: d,
          curve: AppMotion.curve,
          decoration: BoxDecoration(
            color: selected ? Color.alphaBlend(color.withValues(alpha: 0.07), AppColors.surface) : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: selected ? color.withValues(alpha: 0.55) : AppColors.border, width: selected ? 1.4 : 1),
            boxShadow: selected ? AppShadows.none : AppShadows.card,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              onTap: () {
                Haptics.select();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.sm, AppSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: AppIconSize.sm, color: count > 0 || selected ? color : AppColors.textTertiary),
                    const SizedBox(height: AppSpace.sm),
                    Text('$count', style: AppText.figure.copyWith(color: count > 0 ? AppColors.textPrimary : AppColors.textTertiary)),
                    const SizedBox(height: 2),
                    Text(label, style: AppText.caption, maxLines: 2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
