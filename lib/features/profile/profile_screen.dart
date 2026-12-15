import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/status_badge.dart';
import '../../shared/components/brand.dart';
import '../hr/data/hr_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';
import '../geofence/service/geofence_tracker.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await confirmSheet(context, title: 'Sign out?', message: 'You will need your password to sign in again on this device.', confirmLabel: 'Sign out', destructive: true);
    if (!ok) return;
    // Tells the server tracking stopped on purpose, while the session still works.
    await ref.read(geofenceTrackerProvider.notifier).signOut();
    await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const Scaffold(body: SkeletonList());
    final b = me.business;

    Widget link(IconData icon, String label, VoidCallback onTap, {String? trailing}) => InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
          child: Row(
            children: [
              IconTile.neutral(icon, size: 34),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Text(label, style: AppText.bodyStrong)),
              if (trailing != null) Text(trailing, style: AppText.caption),
              const Icon(AppIcons.chevronRight, size: AppIconSize.md, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );

    final pushed = GoRouter.of(context).canPop();
    return Scaffold(
      appBar: pushed ? const AppTopBar(title: Text('Profile')) : null,
      body: SafeArea(
        bottom: false,
        top: !pushed,
        child: RefreshIndicator(
          onRefresh: () => ref.read(sessionProvider.notifier).reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.xxl),
            children: [
              if (!pushed) const PageTitle('Profile', subtitle: 'Your account and workspace', padding: EdgeInsets.fromLTRB(0, AppSpace.lg, 0, AppSpace.lg)),
              AppCard(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Avatar(me.name, size: 60, ring: true),
                        const SizedBox(width: AppSpace.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(me.name, style: AppText.title),
                              const SizedBox(height: 2),
                              Text(me.email, style: AppText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (me.roleName.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.lg),
                      Wrap(
                        spacing: AppSpace.sm,
                        runSpacing: AppSpace.sm,
                        children: [
                          if (me.roleName.isNotEmpty) StatusBadge('ROLE', label: me.roleName, tone: Tone.primary, dense: true),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (b != null) ...[
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  title: 'Workspace',
                  children: [
                    KeyValueRow('Company', b.name),
                    if (b.gstin.isNotEmpty) KeyValueRow('GSTIN', b.gstin),
                    if (b.state.isNotEmpty) KeyValueRow('State', b.state),
                    if (me.financialYear != null) KeyValueRow('Financial year', me.financialYear!.label),
                    KeyValueRow('Products', me.access.products.join(' + ')),
                    if (b.plan != null) KeyValueRow('Plan', statusLabel(b.plan!)),
                    if (b.subscriptionEndsAt != null) KeyValueRow('Renews', Dates.day(b.subscriptionEndsAt)),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (me.isEmployee && me.access.canAny(SelfPerms.any)) ...[link(AppIcons.employee, 'My workspace', () => context.push('/hr/me')), const Divider(indent: 66)],
                    link(AppIcons.key, 'Change password', () => context.push('/change-password')),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              AppCard(
                padding: EdgeInsets.zero,
                onTap: () => _signOut(context, ref),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
                    child: Row(
                      children: [
                        const IconTile(AppIcons.logout, size: 34, color: AppColors.danger, background: AppColors.dangerBg),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text('Sign out', style: AppText.bodyStrong.copyWith(color: AppColors.danger)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xxl),
              const Center(child: NexoraMark(size: 28)),
              const SizedBox(height: AppSpace.sm),
              const Center(child: Text('${AppConfig.appName} ${AppConfig.version} · by ${AppConfig.company}', style: AppText.caption)),
            ],
          ),
        ),
      ),
    );
  }
}
