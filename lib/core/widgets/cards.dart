import 'package:flutter/material.dart';

import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../utils/dates.dart';
import 'motion.dart';

/// White card with a hairline border and a soft, tight shadow. One level
/// only: cards never nest. Tappable cards ink in indigo and dip slightly
/// while pressed.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.onLongPress,
    this.color,
    this.borderColor,
    this.elevated = true,
    this.radius = AppRadius.card,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Color? borderColor;

  /// Soft shadow under the card. Off for cards on a tinted background.
  final bool elevated;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null || onLongPress != null;
    final card = DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: elevated && color == null ? AppShadows.card : AppShadows.none),
      child: Material(
        color: color ?? AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: borderColor ?? AppColors.cardLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, onLongPress: onLongPress, child: Padding(padding: padding, child: child)),
      ),
    );
    return tappable ? Pressable(child: card) : card;
  }
}

/// Titled group of rows inside a single card (detail screens).
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.children, this.trailing, this.icon, this.padding = const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.md)});
  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final IconData? icon;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, trailing == null ? AppSpace.lg : AppSpace.xs, AppSpace.sm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 28),
            child: Row(children: [
              if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: AppColors.textTertiary), const SizedBox(width: AppSpace.sm)],
              Expanded(child: Semantics(header: true, child: Text(title, style: AppText.label.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)))),
              ?trailing,
            ]),
          ),
        ),
        const Divider(),
        Padding(padding: padding, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      ]),
    );
  }
}

/// Section heading between blocks on a scrolling page: a title, an optional
/// one-line subtitle, and an optional "View all"-style link.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.section, AppSpace.xs, AppSpace.md)});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final hasLink = action != null && onAction != null;
    return Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: AppText.headline)),
            if (subtitle != null && subtitle!.isNotEmpty) ...[const SizedBox(height: 2), Text(subtitle!, style: AppText.caption)],
          ]),
        ),
        if (hasLink)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(48, 36), padding: const EdgeInsets.symmetric(horizontal: 10), textStyle: AppText.label.copyWith(fontWeight: FontWeight.w600)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Text(action!), const SizedBox(width: 2), const Icon(AppIcons.chevronRight, size: AppIconSize.sm)]),
          )
        else if (action != null)
          Padding(padding: const EdgeInsets.only(right: AppSpace.md, bottom: 2), child: Text(action!, style: AppText.caption)),
      ]),
    );
  }
}

/// Label on the left, value on the right; values may wrap.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.valueStyle, this.emphasize = false, this.trailing});
  final String label;
  final String value;
  final TextStyle? valueStyle;
  final bool emphasize;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 4, child: Text(label, style: emphasize ? AppText.bodyStrong : AppText.secondary)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          flex: 6,
          child: trailing ??
              Text(
                value.isEmpty ? '—' : value,
                textAlign: TextAlign.right,
                style: valueStyle ?? (emphasize ? AppText.figureSmall.copyWith(fontSize: 15.5) : AppText.body.copyWith(fontWeight: FontWeight.w500, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
        ),
      ]),
    );
  }
}

/// Header block for a record: icon tile, title, subtitle, status, and an
/// optional headline amount.
class RecordHeader extends StatelessWidget {
  const RecordHeader({super.key, required this.title, this.subtitle, this.icon, this.badge, this.amount, this.amountLabel, this.footer});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? badge;
  final String? amount;
  final String? amountLabel;

  /// Extra line under the amount (due, paid…).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg + 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[IconTile(icon!, size: 44), const SizedBox(width: AppSpace.md)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.title),
              if (subtitle != null && subtitle!.isNotEmpty) ...[const SizedBox(height: 3), Text(subtitle!, style: AppText.secondary)],
            ]),
          ),
          if (badge != null) ...[const SizedBox(width: AppSpace.sm), badge!],
        ]),
        if (amount != null) ...[
          const SizedBox(height: AppSpace.lg),
          const Divider(),
          const SizedBox(height: AppSpace.md),
          Text(amountLabel ?? 'Amount', style: AppText.label),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(amount!, style: AppText.hero)),
        ],
        if (footer != null) ...[const SizedBox(height: AppSpace.sm), footer!],
      ]),
    );
  }
}

/// Rounded-square icon chip. Indigo by default; pass colours for a tone.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color = AppColors.primary, this.background = AppColors.primarySoft, this.size = 40});

  /// Grey chip for lists where colour would be noise.
  const IconTile.neutral(this.icon, {super.key, this.size = 36})
      : color = AppColors.textSecondary,
        background = AppColors.surfaceSunken;

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 36, this.ring = false});
  final String name;
  final double size;

  /// White ring, for avatars on a photo or tinted background.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    // Stable colour per name, from the restrained chart palette.
    final hue = AppColors.chart[name.codeUnits.fold<int>(0, (a, b) => a + b) % AppColors.chart.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.alphaBlend(hue.withValues(alpha: 0.13), AppColors.surface),
        shape: BoxShape.circle,
        border: ring ? Border.all(color: AppColors.surface, width: 2) : null,
      ),
      child: Text(initials(name), style: AppText.label.copyWith(color: hue, fontWeight: FontWeight.w600, fontSize: size * 0.36, letterSpacing: 0.2)),
    );
  }
}

/// Tappable list row used by every list screen: leading, title/subtitle/meta,
/// trailing figure + badge.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.title, this.subtitle, this.leading, this.trailingTop, this.trailingBottom, this.onTap, this.meta});
  final String title;
  final String? subtitle;
  final String? meta;
  final Widget? leading;
  final Widget? trailingTop;
  final Widget? trailingBottom;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasTrailing = trailingTop != null || trailingBottom != null;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.lg, AppSpace.md + 2),
      child: Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: AppSpace.md)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: AppText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            if (meta != null && meta!.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(meta!, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ]),
        ),
        if (hasTrailing) ...[
          const SizedBox(width: AppSpace.md),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            ?trailingTop,
            if (trailingTop != null && trailingBottom != null) const SizedBox(height: 6),
            ?trailingBottom,
          ]),
        ] else if (onTap != null) ...[
          const SizedBox(width: AppSpace.sm),
          const Icon(AppIcons.chevronRight, size: AppIconSize.sm, color: AppColors.textTertiary),
        ],
      ]),
    );
  }
}

/// A tinted message strip: what's waiting, what changed, what to know.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.title,
    this.icon = AppIcons.info,
    this.color = AppColors.info,
    this.background = AppColors.infoBg,
    this.line = AppColors.infoLine,
    this.onTap,
    this.action,
  });
  final String? title;
  final String message;
  final IconData icon;
  final Color color;
  final Color background;
  final Color line;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: background,
      borderColor: line,
      elevated: false,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(AppSpace.md + 2, AppSpace.md, AppSpace.md, AppSpace.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: AppIconSize.md, color: color)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) Text(title!, style: AppText.bodyStrong.copyWith(color: color)),
            Text(message, style: AppText.secondary.copyWith(color: Color.lerp(color, AppColors.textPrimary, 0.35))),
          ]),
        ),
        if (action != null) action! else if (onTap != null) Icon(AppIcons.chevronRight, size: AppIconSize.md, color: color),
      ]),
    );
  }
}

/// Large title at the top of a tab root (Approvals, Payroll, Profile…):
/// the screen's name, one line of context, and optional actions.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.trailing, this.padding = const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.lg, AppSpace.gutter, AppSpace.md)});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: AppText.pageTitle)),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: AppText.secondary),
            ],
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.sm), trailing!],
      ]),
    );
  }
}
