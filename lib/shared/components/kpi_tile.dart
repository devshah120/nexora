import 'package:flutter/material.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/cards.dart';
import '../../features/dashboard/data/dashboard_models.dart';

/// Formats a server KPI by its `kind` without any arithmetic.
String formatKpiValue(Kpi k, {bool compact = false}) => switch (k.kind) {
      'money' => compact ? Money.compact(k.value) : Money.format(k.value),
      'percent' => '${k.value}%',
      _ => Money.format(k.value, decimals: 0, showSymbol: false),
    };

Color kpiToneColor(String? tone) => switch (tone) {
      'good' => AppColors.success,
      'warn' => AppColors.warning,
      'bad' => AppColors.danger,
      _ => AppColors.textTertiary,
    };

Color _toneBg(String? tone) => switch (tone) {
      'good' => AppColors.successBg,
      'warn' => AppColors.warningBg,
      'bad' => AppColors.dangerBg,
      _ => AppColors.surfaceSunken,
    };

/// The server's word for a KPI's tone, shown beside the dot so the meaning
/// never rests on colour alone.
String? kpiToneLabel(String? tone) => switch (tone) {
      'good' => 'On track',
      'warn' => 'Watch',
      'bad' => 'Attention',
      _ => null,
    };

/// One metric: what it is (label + icon), its value, and the server's hint.
/// Figures are shown exactly as the server computed them.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.kpi, this.icon, this.onTap, this.emphasis = false});
  final Kpi kpi;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final toneLabel = kpiToneLabel(kpi.tone);
    final toneColor = kpiToneColor(kpi.tone);
    return Semantics(
      label: '${kpi.label}: ${formatKpiValue(kpi)}${toneLabel == null ? '' : ', $toneLabel'}',
      button: onTap != null,
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(AppSpace.md + 2, AppSpace.md + 2, AppSpace.md, AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (icon != null) ...[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: _toneBg(kpi.tone == 'neutral' ? null : kpi.tone), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: AppIconSize.xs, color: kpi.tone == null || kpi.tone == 'neutral' ? AppColors.textSecondary : toneColor),
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            Expanded(child: Text(kpi.label, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (onTap != null) const Icon(AppIcons.arrowUpRight, size: AppIconSize.xs, color: AppColors.textTertiary),
          ]),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatKpiValue(kpi, compact: !emphasis), style: emphasis ? AppText.figure : AppText.figure.copyWith(fontSize: 20)),
          ),
          if (toneLabel != null || (kpi.hint != null && emphasis)) ...[
            const SizedBox(height: 4),
            Row(children: [
              if (toneLabel != null) ...[
                Container(width: 6, height: 6, decoration: BoxDecoration(color: toneColor, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(toneLabel, style: AppText.caption.copyWith(color: toneColor, fontWeight: FontWeight.w600, fontSize: 11.5)),
                if (kpi.hint != null && emphasis) const SizedBox(width: 6),
              ],
              if (kpi.hint != null && emphasis) Expanded(child: Text(kpi.hint!, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ],
        ]),
      ),
    );
  }
}
