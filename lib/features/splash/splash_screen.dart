import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../shared/components/animated_mark.dart';
import '../../core/theme/app_icons.dart';

/// Launch screen: the NEXORA mark assembles stroke by stroke, a light sweeps
/// across it and the wordmark settles in. The session is checked in parallel;
/// the router moves on once both the check and the animation are done.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final session = ref.read(sessionProvider.notifier);
    final checking = session.check();
    if (reduceMotion) {
      _anim.value = 1;
    } else {
      await _anim.forward().orCancel.catchError((_) {});
    }
    final next = await checking;
    if (mounted) session.apply(next);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final p = _anim.value;
            // Wordmark: fades and rises in while the letters close up.
            final word = Curves.easeOutCubic.transform(((p - 0.55) / 0.45).clamp(0.0, 1.0));
            final tagline = Curves.easeOut.transform(((p - 0.75) / 0.25).clamp(0.0, 1.0));
            final settle = 1 + 0.04 * (1 - Curves.easeOutBack.transform(((p - 0.7) / 0.3).clamp(0.0, 1.0)));
            return Column(children: [
              const Spacer(flex: 3),
              Center(
                child: Transform.scale(
                  scale: p < 0.7 ? 1 : settle,
                  child: CustomPaint(size: const Size(96, 60), painter: NexoraMarkPainter(p)),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              Opacity(
                opacity: word,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - word)),
                  child: Text('NEXORA', style: AppText.display.copyWith(letterSpacing: 3 + 5 * (1 - word))),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Opacity(opacity: tagline, child: const Text('Enterprise resource planning & people', style: AppText.secondary)),
              const Spacer(flex: 2),
              if (session is SessionUnreachable)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                  child: Column(children: [
                    Text(session.message, style: AppText.secondary, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpace.md),
                    AppButton.secondary(label: 'Try again', icon: AppIcons.refresh, onPressed: () => ref.read(sessionProvider.notifier).restore()),
                  ]),
                )
              else
                Opacity(opacity: p >= 1 ? 1 : 0, child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
              const Spacer(),
              Opacity(opacity: tagline, child: Text('by BondByte', style: AppText.caption.copyWith(letterSpacing: 0.4))),
              const SizedBox(height: AppSpace.xl),
            ]);
          },
        ),
      ),
    );
  }
}
