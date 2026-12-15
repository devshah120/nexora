import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';

/// Placeholder block with a soft light sweep. Skeletons match the shape of
/// the content they stand in for, so the layout doesn't jump when data
/// arrives. Static (no sweep) when the user asked for less motion.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = AppRadius.sm});
  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(color: AppColors.skeleton, borderRadius: BorderRadius.circular(widget.radius)),
    );
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          child: box,
          builder: (context, child) {
            // Sweep from left (-1) to right (+2) across the block.
            final x = -1.0 + 3.0 * _c.value;
            return ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x, 0),
                colors: const [AppColors.skeleton, AppColors.skeletonHighlight, AppColors.skeleton],
                stops: const [0.1, 0.5, 0.9],
              ).createShader(rect),
              child: child,
            );
          },
        ),
      ),
    );
  }
}

/// List-shaped loading state.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 6, this.padding = const EdgeInsets.all(AppSpace.gutter)});
  final int count;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      // shrinkWrap: also used inside other scroll views (list headers).
      child: ListView.separated(
        padding: padding,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (_, i) => Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.card, border: Border.all(color: AppColors.border)),
          child: Row(children: [
            const Skeleton(width: 40, height: 40, radius: AppRadius.md),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Skeleton(width: i.isEven ? 160 : 120, height: 13),
                const SizedBox(height: AppSpace.sm),
                Skeleton(width: i.isEven ? 100 : 140, height: 10),
              ]),
            ),
            const SizedBox(width: AppSpace.md),
            const Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Skeleton(width: 64, height: 13), SizedBox(height: AppSpace.sm), Skeleton(width: 44, height: 16, radius: AppRadius.pill)]),
          ]),
        ),
      ),
    );
  }
}

/// Nothing to show: a quiet icon in a ringed circle, a title, one line of
/// guidance and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.message, this.icon = AppIcons.inbox, this.action, this.tone});
  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;

  /// Icon colour; grey by default.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = tone ?? AppColors.textTertiary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.xxxl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceSunken.withValues(alpha: 0.6)),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, border: Border.all(color: AppColors.border), boxShadow: AppShadows.card),
              child: Icon(icon, color: c, size: 24),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(title, style: AppText.headline, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: AppSpace.xs + 2),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: Text(message!, style: AppText.secondary, textAlign: TextAlign.center)),
          ],
          if (action != null) ...[const SizedBox(height: AppSpace.xl), action!],
        ]),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry, this.compact = false});
  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final e = error is ApiException ? error as ApiException : null;
    final (icon, title, tone) = switch (e) {
      ApiException(isNetwork: true) => (AppIcons.offline, "You're offline", AppColors.textSecondary),
      ApiException(isForbidden: true, isProductNotEnabled: true) => (AppIcons.lock, 'Not in your plan', AppColors.textSecondary),
      ApiException(isForbidden: true) => (AppIcons.lock, 'No access', AppColors.textSecondary),
      ApiException(isNotFound: true) => (AppIcons.searchOff, 'Not found', AppColors.textSecondary),
      _ => (AppIcons.error, "Couldn't load this", AppColors.danger),
    };
    final message = e?.displayMessage ?? 'Something went wrong. Try again.';
    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.md),
        child: Row(children: [
          Icon(icon, color: tone, size: AppIconSize.md),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(message, style: AppText.secondary)),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
        ]),
      );
    }
    return EmptyState(
      icon: icon,
      tone: tone,
      title: title,
      message: message,
      action: onRetry == null || (e?.isForbidden ?? false) ? null : AppButton.secondary(label: 'Try again', icon: AppIcons.refresh, onPressed: onRetry),
    );
  }
}

/// Renders an [AsyncValue]: data wins (so a background refresh never blanks
/// the screen), then error, then the loading placeholder. Data fades in.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.builder, this.onRetry, this.loading});
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    final String key;
    if (value.hasValue) {
      child = builder(value.requireValue);
      key = 'data';
    } else if (value.hasError) {
      child = ErrorState(error: value.error!, onRetry: onRetry);
      key = 'error';
    } else {
      child = loading ?? const SkeletonList();
      key = 'loading';
    }
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.base),
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.exit,
      // Keep the incoming child's own layout (it is usually a scroll view).
      layoutBuilder: (current, previous) => Stack(fit: StackFit.passthrough, children: [...previous, ?current]),
      child: KeyedSubtree(key: ValueKey(key), child: child),
    );
  }
}
