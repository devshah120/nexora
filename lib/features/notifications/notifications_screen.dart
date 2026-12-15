import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/links.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../approvals/data/approval_repository.dart';
import 'notification_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

enum _Filter { all, unread }

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _Filter _filter = _Filter.all;
  NotificationFeed? _feed;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _feed == null;
      _error = null;
    });
    try {
      final feed = await ref.read(notificationRepositoryProvider).feed(unreadOnly: _filter == _Filter.unread);
      if (mounted) setState(() => _feed = feed);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      setState(() => _feed = NotificationFeed(unread: (_feed!.unread - 1).clamp(0, 1 << 30), items: [for (final x in _feed!.items) x.id == n.id ? x.markRead() : x]));
      ref.read(notificationRepositoryProvider).markRead([n.id]).then((_) => ref.invalidate(unreadNotificationsProvider)).ignore();
    }
    final route = appRouteForWebHref(n.href);
    if (route == null) {
      Toast.show(context, 'This one opens on the NEXORA website only.');
      return;
    }
    await context.push<bool>(route);
    ref.invalidate(approvalCountsProvider);
  }

  Future<void> _markAll() async {
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      ref.invalidate(unreadNotificationsProvider);
      await _load();
      if (mounted) Toast.success(context, 'All caught up');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;
    return Scaffold(
      appBar: AppTopBar(
        title: const Text('Notifications'),
        actions: [
          if ((feed?.unread ?? 0) > 0) TextButton(onPressed: _markAll, child: const Text('Mark all read')),
          const SizedBox(width: AppSpace.xs),
        ],
      ),
      body: Column(children: [
        ChoiceChips<_Filter>(
          options: _Filter.values,
          selected: _filter,
          labelOf: (f) => f == _Filter.all ? 'All' : 'Unread${(feed?.unread ?? 0) > 0 ? ' (${feed!.unread})' : ''}',
          onSelected: (f) {
            setState(() => _filter = f);
            _load();
          },
        ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading
                ? const SkeletonList()
                : _error != null
                    ? ListView(children: [ErrorState(error: _error!, onRetry: _load)])
                    : feed!.items.isEmpty
                        ? ListView(children: [
                            EmptyState(
                              icon: AppIcons.bell,
                              title: _filter == _Filter.unread ? 'No unread notifications' : 'No notifications yet',
                              message: "You'll be told here when an approval waits for you, or a decision or comment lands on one of yours.",
                            ),
                          ])
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
                            itemCount: feed.items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                            itemBuilder: (_, i) => _NoticeTile(n: feed.items[i], onTap: () => _open(feed.items[i])),
                          ),
          ),
        ),
      ]),
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.n, required this.onTap});
  final AppNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (n.kind) {
      'APPROVAL_PENDING' => (AppIcons.pending, AppColors.primary, AppColors.primarySoft),
      'APPROVAL_DECIDED' => (AppIcons.approvals, AppColors.success, AppColors.successBg),
      'APPROVAL_COMMENT' => (AppIcons.chat, AppColors.info, AppColors.infoBg),
      _ => (AppIcons.bell, AppColors.textSecondary, AppColors.neutralBg),
    };
    return Semantics(
      label: '${n.read ? '' : 'Unread. '}${n.title}',
      button: true,
      child: AppCard(
        onTap: onTap,
        color: n.read ? AppColors.surface : Color.alphaBlend(AppColors.primary.withValues(alpha: 0.03), AppColors.surface),
        borderColor: n.read ? null : AppColors.primaryBorder,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconTile(icon, color: color, background: bg, size: 36),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(n.title, style: n.read ? AppText.body : AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: AppSpace.sm),
                Text(Dates.relative(n.at), style: AppText.caption),
              ]),
              if (n.body.isNotEmpty) ...[const SizedBox(height: 2), Text(n.body, style: AppText.secondary, maxLines: 2, overflow: TextOverflow.ellipsis)],
              const SizedBox(height: 4),
              Text(n.category, style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (!n.read) ...[
            const SizedBox(width: AppSpace.sm),
            Container(margin: const EdgeInsets.only(top: 6), width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
          ],
        ]),
      ),
    );
  }
}
