import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/components/pdf_open.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

final _payslipsProvider = FutureProvider.autoDispose<List<PayslipRow>>((ref) => ref.watch(hrSelfRepositoryProvider).payslips());

/// Salary slips (last 24 months). The PDF is the server's own rendering
/// (`renderPayslipsPdf`), opened in the device's PDF viewer.
class MyPayslipsScreen extends StatelessWidget {
  const MyPayslipsScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(appBar: AppTopBar(title: Text('My payslips')), body: MyPayslipsBody());
}

/// The list itself, also shown inside the Payroll tab.
class MyPayslipsBody extends ConsumerStatefulWidget {
  const MyPayslipsBody({super.key});

  @override
  ConsumerState<MyPayslipsBody> createState() => _MyPayslipsBodyState();
}

class _MyPayslipsBodyState extends ConsumerState<MyPayslipsBody> {
  String? _downloading;

  Future<void> _open(PayslipRow p) async {
    setState(() => _downloading = p.id);
    await openPdf(context, () => ref.read(hrSelfRepositoryProvider).payslipPdf(p.id), 'payslip-${p.period}');
    if (mounted) setState(() => _downloading = null);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_payslipsProvider);
    return AsyncView<List<PayslipRow>>(
      value: async,
      onRetry: () => ref.invalidate(_payslipsProvider),
      builder: (list) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(_payslipsProvider),
        child: list.isEmpty
            ? ListView(children: const [EmptyState(icon: AppIcons.payslip, title: 'No payslips yet', message: 'Payslips appear here once a payroll that includes you is approved.')])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                itemBuilder: (_, i) {
                  final p = list[i];
                  return ListRow(
                    onTap: _downloading == null ? () => _open(p) : null,
                    leading: const IconTile(AppIcons.payslip, size: 38),
                    title: p.period,
                    subtitle: 'Net pay ${Money.format(p.netPay)}',
                    trailingTop: _downloading == p.id
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(AppIcons.download, size: 20, color: AppColors.primary),
                    trailingBottom: StatusBadge(p.status, dense: true),
                  );
                },
              ),
      ),
    );
  }
}
