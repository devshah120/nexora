import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/cards.dart';
import '../../shared/components/brand.dart';
import 'onboarding_state.dart';
import '../../core/theme/app_icons.dart';

class _Page {
  const _Page(this.icon, this.title, this.body, this.points);
  final IconData icon;
  final String title;
  final String body;
  final List<(IconData, String)> points;
}

const _pages = [
  _Page(AppIcons.insights, 'Your business, live', 'Sales, purchases, receivables and stock from the same ledger your team uses on the web.', [
    (AppIcons.trendingUp, 'Real-time KPIs and trends'),
    (AppIcons.invoice, 'Invoices, orders and payments'),
    (AppIcons.package, 'Stock on hand with barcode scan'),
  ]),
  _Page(AppIcons.verified, 'Approvals in your pocket', 'Approve, reject or send back the moment a request reaches you, with the full trail in view.', [
    (AppIcons.layers, 'Multi-stage approval timeline'),
    (AppIcons.forum, 'Comments on every request'),
    (AppIcons.bellRing, 'Notified when it is your turn'),
  ]),
  _Page(AppIcons.employee, 'Your workday, sorted', 'Punch in, apply for leave, file claims and download payslips without opening a laptop.', [
    (AppIcons.punch, 'One-tap check in and out'),
    (AppIcons.leave, 'Leave balances and requests'),
    (AppIcons.payroll, 'Payslips, claims and advances'),
  ]),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pager = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  /// Reduced motion: jump instead of sliding.
  void _next() => AppMotion.reduced(context) ? _pager.jumpToPage(_index + 1) : _pager.nextPage(duration: AppMotion.slow, curve: AppMotion.curve);

  Future<void> _finish() async {
    await ref.read(onboardedProvider.notifier).complete();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.md, AppSpace.sm, 0),
            child: Row(children: [
              const NexoraWordmark(size: 30),
              const Spacer(),
              if (!last) TextButton(onPressed: _finish, child: const Text('Skip')),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pager,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => _PageView(page: _pages[i]),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _pages.length; i++)
              AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.base),
                curve: AppMotion.curve,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(color: i == _index ? AppColors.primary : AppColors.borderStrong, borderRadius: AppRadius.chip),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.lg),
            child: AppButton(
              label: last ? 'Get started' : 'Continue',
              expand: true,
              onPressed: last ? _finish : _next,
            ),
          ),
        ]),
      ),
    );
  }
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page});
  final _Page page;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: AppSpace.xxxl),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.primaryBorder)),
          child: ExcludeSemantics(child: Icon(page.icon, color: AppColors.primary, size: 30)),
        ),
        const SizedBox(height: AppSpace.xl),
        Text(page.title, style: AppText.display),
        const SizedBox(height: AppSpace.md),
        Text(page.body, style: AppText.body.copyWith(color: AppColors.textSecondary, fontSize: 16, height: 1.5)),
        const SizedBox(height: AppSpace.xl),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
          child: Column(children: [
            for (var i = 0; i < page.points.length; i++) ...[
              if (i > 0) const Divider(indent: 32 + AppSpace.md),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Row(children: [
                  IconTile.neutral(page.points[i].$1, size: 32),
                  const SizedBox(width: AppSpace.md),
                  Expanded(child: Text(page.points[i].$2, style: AppText.body)),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
