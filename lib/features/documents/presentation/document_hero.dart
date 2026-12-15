import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../data/document_models.dart';

/// Invoice-style header for a sales or purchase document: who it's with,
/// its number and dates, the grand total, and, once posted, how much of it
/// is settled. Every figure is the server's string; the settlement bar's
/// width is the only thing derived here, and it is drawing, not money.
class DocumentHero extends StatelessWidget {
  const DocumentHero({super.key, required this.doc, required this.type});
  final DocumentRecord doc;
  final DocType type;

  @override
  Widget build(BuildContext context) {
    final d = doc;
    final party = d.partyName.isEmpty ? d.number : d.partyName;
    final settled = d.paidAmount != null && d.dueAmount != null && d.status != 'DRAFT' && d.status != 'CANCELLED';
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg + 2, AppSpace.lg + 2, AppSpace.lg, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            d.partyName.isEmpty ? IconTile(type.icon, size: 44) : Avatar(party, size: 44),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(party, style: AppText.headline.copyWith(fontSize: 17)),
                const SizedBox(height: 2),
                Text('${type.label} · ${d.number}', style: AppText.secondary),
              ]),
            ),
            const SizedBox(width: AppSpace.sm),
            StatusBadge(d.status),
          ]),
        ),
        const SizedBox(height: AppSpace.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg + 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Grand total', style: AppText.label),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Money.format(d.grandTotal), style: AppText.hero)),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg + 2),
          child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
            _Meta(icon: AppIcons.calendar, text: Dates.day(d.date)),
            if (d.dueDate != null) _Meta(icon: AppIcons.clock, text: 'Due ${Dates.day(d.dueDate)}'),
            _Meta(icon: AppIcons.receipt, text: d.intraState ? 'CGST + SGST' : 'IGST'),
          ]),
        ),
        if (settled) ...[
          const SizedBox(height: AppSpace.lg),
          const Divider(),
          Padding(padding: const EdgeInsets.fromLTRB(AppSpace.lg + 2, AppSpace.md, AppSpace.lg + 2, AppSpace.lg), child: _Settlement(doc: d)),
        ] else
          const SizedBox(height: AppSpace.lg + 2),
      ]),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: AppColors.surfaceSunken.withValues(alpha: 0.7), borderRadius: AppRadius.chip),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: AppColors.textTertiary),
        const SizedBox(width: 5),
        Text(text, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
      ]),
    );
  }
}

/// Paid vs due, as text (exact) and as a bar (approximate, drawing only).
class _Settlement extends StatelessWidget {
  const _Settlement({required this.doc});
  final DocumentRecord doc;

  @override
  Widget build(BuildContext context) {
    final paid = double.tryParse(doc.paidAmount ?? '') ?? 0;
    final total = double.tryParse(doc.grandTotal) ?? 0;
    final share = total <= 0 ? 0.0 : (paid / total).clamp(0.0, 1.0);
    final fullyPaid = Money.isZero(doc.dueAmount);
    final barColor = fullyPaid ? AppColors.success : AppColors.primary;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _Figure(label: 'Paid', value: Money.format(doc.paidAmount), color: AppColors.success)),
        const SizedBox(width: AppSpace.md),
        Expanded(child: _Figure(label: 'Balance due', value: Money.format(doc.dueAmount), color: fullyPaid ? AppColors.textTertiary : AppColors.warning, alignEnd: true)),
      ]),
      const SizedBox(height: AppSpace.md),
      Semantics(
        label: fullyPaid ? 'Fully paid' : '${(share * 100).round()} percent paid',
        child: ClipRRect(
          borderRadius: AppRadius.chip,
          child: SizedBox(
            height: 8,
            child: Stack(children: [
              Container(color: AppColors.surfaceSunken),
              TweenAnimationBuilder<double>(
                duration: AppMotion.of(context, AppMotion.chart),
                curve: AppMotion.emphasized,
                tween: Tween(begin: 0, end: share),
                builder: (_, v, _) => FractionallySizedBox(widthFactor: v, child: Container(color: barColor)),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.color, this.alignEnd = false});
  final String label;
  final String value;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      const SizedBox(height: 2),
      FittedBox(fit: BoxFit.scaleDown, alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft, child: Text(value, style: AppText.figureSmall.copyWith(fontSize: 16))),
    ]);
  }
}
