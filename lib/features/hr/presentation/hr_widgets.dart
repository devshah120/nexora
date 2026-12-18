import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import '../../location/location_gate.dart';
import '../../../core/theme/app_icons.dart';

/// Today's attendance with the one-tap check in / check out. The server
/// decides which it is from today's record and the shift.
class PunchCard extends ConsumerStatefulWidget {
  const PunchCard({super.key, this.linkToWorkspace = false});
  final bool linkToWorkspace;

  @override
  ConsumerState<PunchCard> createState() => _PunchCardState();
}

class _PunchCardState extends ConsumerState<PunchCard> {
  bool _busy = false;

  Future<void> _punch() async {
    setState(() => _busy = true);
    try {
      final Position at;
      try {
        at = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      } catch (e) {
        debugPrint('punch location: $e');
        if (mounted) Toast.show(context, 'Could not get your location. Turn on location and try again.', tone: Tone.warning);
        await ref.read(locationGateProvider.notifier).check();
        return;
      }
      final (_, message) = await ref.read(hrSelfRepositoryProvider).punch(
            latitude: at.latitude,
            longitude: at.longitude,
            accuracy: at.accuracy.isFinite ? at.accuracy : null,
            mocked: at.isMocked,
          );
      ref.invalidate(selfAttendanceProvider);
      if (mounted) Toast.success(context, message);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final async = ref.watch(selfAttendanceProvider((now.year, now.month)));
    return AppCard(
      child: async.when(
        loading: () => const Row(children: [Skeleton(width: 40, height: 40, radius: 10), SizedBox(width: AppSpace.md), Expanded(child: Skeleton(height: 14)), SizedBox(width: AppSpace.md), Skeleton(width: 96, height: 36, radius: 10)]),
        error: (e, _) => ErrorState(error: e, compact: true, onRetry: () => ref.invalidate(selfAttendanceProvider)),
        data: (m) {
          final t = m.today;
          final (label, sub) = !t.checkedIn
              ? ('Not checked in', t.shiftName.isEmpty ? Dates.weekday(now) : '${t.shiftName} · ${t.shiftStart}–${t.shiftEnd}')
              : !t.checkedOut
                  ? ('Checked in at ${t.checkIn}', t.shiftEnd.isEmpty ? 'Working' : 'Shift ends ${t.shiftEnd}')
                  : ('${t.checkIn} – ${t.checkOut}', 'Done for today');
          final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppText.bodyStrong),
            Text(sub, style: AppText.caption),
          ]);
          return Row(children: [
            IconTile(
              t.checkedIn && !t.checkedOut ? AppIcons.timer : AppIcons.punch,
              color: t.checkedIn ? AppColors.success : AppColors.primary,
              background: t.checkedIn ? AppColors.successBg : AppColors.primarySoft,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(child: widget.linkToWorkspace ? InkWell(onTap: () => context.push('/hr/me'), child: info) : info),
            if (!t.checkedOut)
              AppButton(label: t.checkedIn ? 'Check out' : 'Check in', compact: true, loading: _busy, onPressed: _punch)
            else
              const StatusBadge('COMPLETED', label: 'Done'),
          ]);
        },
      ),
    );
  }
}

/// Horizontal strip of leave balances.
class LeaveBalanceStrip extends StatelessWidget {
  const LeaveBalanceStrip({super.key, required this.balances, this.onTap});
  final List<LeaveBalance> balances;
  final ValueChanged<LeaveBalance>? onTap;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return const Padding(padding: EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: Text('No leave types are set up for you yet.', style: AppText.secondary));
    }
    return SizedBox(
      // Grows with the system font size instead of clipping.
      height: MediaQuery.textScalerOf(context).scale(108).clamp(108.0, 170.0),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        itemCount: balances.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.sm),
        itemBuilder: (_, i) {
          final b = balances[i];
          final entitled = b.entitled <= 0 ? 1 : b.entitled;
          final ratio = (b.available / entitled).clamp(0, 1).toDouble();
          return SizedBox(
            width: 140,
            child: AppCard(
              onTap: onTap == null ? null : () => onTap!(b),
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.name, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  TextSpan(text: formatQty(b.available), style: AppText.figure),
                  TextSpan(text: ' / ${formatQty(b.entitled)}', style: AppText.caption),
                ])),
                const Spacer(),
                Semantics(
                  label: '${formatQty(b.available)} of ${formatQty(b.entitled)} days left',
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio),
                    duration: AppMotion.of(context, AppMotion.chart),
                    curve: AppMotion.emphasized,
                    builder: (_, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: v, minHeight: 5, backgroundColor: AppColors.surfaceSunken, color: b.isPaid ? AppColors.primary : AppColors.textTertiary),
                    ),
                  ),
                ),
                if (b.pending > 0) ...[const SizedBox(height: 4), Text('${formatQty(b.pending)} pending', style: AppText.caption.copyWith(color: AppColors.warning))],
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Colour per attendance day code (see summarizeMonth in attendance.ts).
(Color fg, Color bg, String label) attendanceCodeStyle(String code) => switch (code) {
      'P' => (AppColors.success, AppColors.successBg, 'Present'),
      'OD' => (AppColors.success, AppColors.successBg, 'On duty'),
      'A' => (AppColors.danger, AppColors.dangerBg, 'Absent'),
      'HD' => (AppColors.warning, AppColors.warningBg, 'Half day'),
      'L' => (AppColors.info, AppColors.infoBg, 'Leave'),
      'LOP' => (AppColors.danger, AppColors.dangerBg, 'Unpaid leave'),
      'H' => (AppColors.accent, AppColors.accentSoft, 'Holiday'),
      'WO' => (AppColors.textTertiary, AppColors.neutralBg, 'Weekly off'),
      '?' => (AppColors.warning, AppColors.surface, 'Not marked'),
      _ => (AppColors.textTertiary, AppColors.surface, ''),
    };
