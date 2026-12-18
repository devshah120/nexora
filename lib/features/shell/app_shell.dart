import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session.dart';
import '../../core/providers.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/motion.dart';
import '../approvals/data/approval_repository.dart';
import '../geofence/presentation/geofence_screen.dart';
import '../geofence/service/geofence_tracker.dart';
import '../hr/data/hr_repository.dart';
import '../location/location_gate.dart';
import '../notifications/notification_repository.dart';

/// Bottom navigation: Home · Modules · Approvals · Payroll · Profile.
/// Payroll only exists for HRMS workspaces, so an ERP-only workspace gets four
/// tabs. Notifications open from the bell in Home's header.
///
/// Badges (approvals waiting, unread notices) refresh every minute while the
/// app is in the foreground, and whenever it comes back to it.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

/// Branch indices in router.dart.
abstract final class ShellTab {
  static const home = 0;
  static const modules = 1;
  static const approvals = 2;
  static const payroll = 3;
  static const profile = 4;
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(seconds: 60), (_) => _refreshBadges());
    WidgetsBinding.instance.addPostFrameCallback((_) => _askLocationOnLaunch());
  }

  /// Once per launch: starts tracking for assigned employees, and asks for
  /// location (after the disclosure) when it isn't allowed yet.
  void _askLocationOnLaunch() {
    if (!mounted || !ref.read(accessProvider).can(SelfPerms.geofence)) return;
    promptWorkLocationOnLaunch(context, ref);
  }

  /// Back in the foreground: carry on if location is allowed. Never prompts.
  void _resumeTracking() {
    if (!mounted || !ref.read(accessProvider).can(SelfPerms.geofence)) return;
    ref.read(geofenceTrackerProvider.notifier).resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshBadges();
      _resumeTracking();
      // Turned off while away: the router goes back to the location screen.
      final me = ref.read(meProvider);
      if (me != null && needsLocation(me)) ref.read(locationGateProvider.notifier).check();
    }
  }

  void _refreshBadges() {
    ref.invalidate(approvalCountsProvider);
    ref.invalidate(unreadNotificationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accessProvider);
    final pending = ref.watch(approvalCountsProvider).value?.mine ?? 0;

    // The tabs this workspace has, by router branch.
    final tabs = <_Tab>[
      const _Tab(ShellTab.home, AppIcons.home, 'Home'),
      const _Tab(ShellTab.modules, AppIcons.modules, 'Modules'),
      _Tab(ShellTab.approvals, AppIcons.approvals, 'Approvals', badge: pending),
      if (access.hasHrms) const _Tab(ShellTab.payroll, AppIcons.payroll, 'Payroll'),
      const _Tab(ShellTab.profile, AppIcons.person, 'Profile'),
    ];
    final current = widget.shell.currentIndex;

    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: _NavBar(
        tabs: tabs,
        current: current,
        onSelect: (branch) {
          if (branch != current) Haptics.select();
          widget.shell.goBranch(branch, initialLocation: branch == current);
          if (branch == ShellTab.approvals) _refreshBadges();
        },
      ),
    );
  }
}

class _Tab {
  const _Tab(this.branch, this.icon, this.label, {this.badge = 0});
  final int branch;
  final IconData icon;
  final String label;
  final int badge;
}

/// Floating navy pill. The selected tab opens into a white pill with its
/// icon and name; the others show their icon (their names stay in the
/// semantics), so the state reads without relying on colour alone.
class _NavBar extends StatelessWidget {
  const _NavBar({required this.tabs, required this.current, required this.onSelect});
  final List<_Tab> tabs;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, bottom + AppSpace.md),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(color: AppColors.navy, borderRadius: AppRadius.chip, boxShadow: AppShadows.navBar),
          child: LayoutBuilder(builder: (context, c) {
            // The selected pill takes a bigger share; the rest split what's left.
            final share = tabs.length <= 3 ? 0.44 : (tabs.length == 4 ? 0.38 : 0.34);
            final wide = c.maxWidth * share;
            final narrow = (c.maxWidth - wide) / (tabs.length - 1).clamp(1, 9);
            return Row(children: [
              for (final t in tabs)
                _NavItem(tab: t, selected: t.branch == current, width: t.branch == current ? wide : narrow, onTap: () => onSelect(t.branch)),
            ]);
          }),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.selected, required this.width, required this.onTap});
  final _Tab tab;
  final bool selected;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.base);
    final badge = tab.badge > 99 ? '99+' : '${tab.badge}';
    final icon = Stack(clipBehavior: Clip.none, children: [
      Icon(tab.icon, size: AppIconSize.md, color: selected ? AppColors.navy : AppColors.onNavyMuted),
      if (tab.badge > 0)
        Positioned(
          top: -7,
          left: 12,
          child: Container(
            constraints: const BoxConstraints(minWidth: 18),
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.danger, borderRadius: AppRadius.chip, border: Border.all(color: selected ? AppColors.surface : AppColors.navy, width: 2)),
            child: Text(badge, style: AppText.caption.copyWith(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1)),
          ),
        ),
    ]);
    return Semantics(
      button: true,
      selected: selected,
      label: tab.badge > 0 ? '${tab.label}, ${tab.badge} waiting' : tab.label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: d,
        curve: AppMotion.emphasized,
        width: width,
        height: double.infinity,
        decoration: BoxDecoration(color: selected ? AppColors.surface : AppColors.surface.withValues(alpha: 0), borderRadius: AppRadius.chip),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            splashColor: AppColors.onNavy.withValues(alpha: 0.12),
            highlightColor: Colors.transparent,
            child: ClipRect(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                icon,
                if (selected) ...[
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(tab.label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: AppText.label.copyWith(color: AppColors.navy, fontWeight: FontWeight.w600)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
