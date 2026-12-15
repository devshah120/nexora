import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

enum Tone { success, warning, danger, info, neutral, primary }

extension ToneColors on Tone {
  Color get fg => switch (this) {
        Tone.success => AppColors.success,
        Tone.warning => AppColors.warning,
        Tone.danger => AppColors.danger,
        Tone.info => AppColors.info,
        Tone.neutral => AppColors.neutral,
        Tone.primary => AppColors.primary,
      };
  Color get bg => switch (this) {
        Tone.success => AppColors.successBg,
        Tone.warning => AppColors.warningBg,
        Tone.danger => AppColors.dangerBg,
        Tone.info => AppColors.infoBg,
        Tone.neutral => AppColors.neutralBg,
        Tone.primary => AppColors.primarySoft,
      };
  Color get line => switch (this) {
        Tone.success => AppColors.successLine,
        Tone.warning => AppColors.warningLine,
        Tone.danger => AppColors.dangerLine,
        Tone.info => AppColors.infoLine,
        Tone.neutral => AppColors.neutralLine,
        Tone.primary => AppColors.primaryBorder,
      };
}

/// One colour language for every status in every module: green = done,
/// amber = waiting on someone, red = stopped, grey = not started.
Tone toneForStatus(String status) {
  final s = status.toUpperCase();
  const success = {
    'APPROVED', 'POSTED', 'PAID', 'COMPLETED', 'ACTIVE', 'RECEIVED', 'DELIVERED', 'DISPATCHED', 'CONFIRMED', 'INVOICED',
    'REIMBURSED', 'PRESENT', 'ISSUED', 'SETTLED', 'CONVERTED', 'ACCEPTED', 'VERIFIED', 'CLOSED', 'FULFILLED', 'CLEARED', 'HIRED',
  };
  const warning = {
    'PENDING', 'PENDING_APPROVAL', 'PARTIALLY_APPROVED', 'PARTIALLY_PAID', 'PARTIALLY_DELIVERED', 'PARTIALLY_INVOICED', 'PARTIALLY_RECEIVED',
    'REQUESTED', 'SENT', 'SUBMITTED', 'OPEN', 'HALF_DAY', 'LATE', 'ON_HOLD', 'SENT_BACK', 'UNMARKED', 'IN_REVIEW', 'PROCESSING',
  };
  const danger = {'REJECTED', 'CANCELLED', 'OVERDUE', 'EXPIRED', 'ABSENT', 'LOCKED', 'DISABLED', 'LOST', 'DAMAGED', 'FAILED', 'UNPAID'};
  const neutral = {'DRAFT', 'INACTIVE', 'DELETED', 'WITHDRAWN', 'WEEKLY_OFF', 'HOLIDAY', 'NA'};
  if (success.contains(s)) return Tone.success;
  if (warning.contains(s)) return Tone.warning;
  if (danger.contains(s)) return Tone.danger;
  if (neutral.contains(s)) return Tone.neutral;
  return Tone.info;
}

/// "PENDING_APPROVAL" → "Pending approval" (sentence case, like the web).
String statusLabel(String status) {
  if (status.isEmpty) return '—';
  final t = status.replaceAll(RegExp(r'[_\-]+'), ' ').toLowerCase().trim();
  return '${t[0].toUpperCase()}${t.substring(1)}';
}

/// Status pill: soft tinted fill, a leading dot and the word, so meaning
/// never rests on colour alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key, this.label, this.tone, this.dense = false});
  final String status;
  final String? label;
  final Tone? tone;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? toneForStatus(status);
    final text = label ?? statusLabel(status);
    return Semantics(
      label: 'Status: $text',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(dense ? 6 : 8, dense ? 2 : 3, dense ? 7 : 9, dense ? 2 : 3),
        decoration: BoxDecoration(color: t.bg, borderRadius: AppRadius.chip, border: Border.all(color: t.line.withValues(alpha: 0.7))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: t.fg, shape: BoxShape.circle)),
          SizedBox(width: dense ? 4 : 5),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: t.fg, fontWeight: FontWeight.w600, fontSize: dense ? 11 : 11.5, height: 1.25))),
        ]),
      ),
    );
  }
}

/// Small rounded count bubble (tabs, nav, tiles).
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.tone = Tone.primary, this.solid = false});
  final int count;
  final Tone tone;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: solid ? tone.fg : tone.bg, borderRadius: AppRadius.chip),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: AppText.caption.copyWith(color: solid ? Colors.white : tone.fg, fontWeight: FontWeight.w700, fontSize: 11.5, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
  }
}
