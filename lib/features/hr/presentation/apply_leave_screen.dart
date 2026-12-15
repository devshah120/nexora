import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../shared/components/date_field.dart';
import '../data/hr_models.dart';
import '../data/hr_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

/// Leave request. The server counts the days (skipping weekly offs and
/// holidays on the employee's calendar), checks the balance after pending
/// requests, and routes it to the approver.
class ApplyLeaveScreen extends ConsumerStatefulWidget {
  const ApplyLeaveScreen({super.key});

  @override
  ConsumerState<ApplyLeaveScreen> createState() => _ApplyLeaveScreenState();
}

class _ApplyLeaveScreenState extends ConsumerState<ApplyLeaveScreen> {
  LeaveBalance? _type;
  DateTime? _from;
  DateTime? _to;
  bool _half = false;
  final _reason = TextEditingController();
  bool _busy = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _sameDay => _from != null && _to != null && Dates.api(_from!) == Dates.api(_to!);

  Future<void> _submit() async {
    final e = <String, String>{};
    if (_type == null) e['leaveTypeId'] = 'Choose a leave type';
    if (_from == null) e['fromDate'] = 'Choose the first day';
    if (_to == null) e['toDate'] = 'Choose the last day';
    if (_from != null && _to != null && _to!.isBefore(_from!)) e['toDate'] = 'Last day is before the first day';
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final msg = await ref
          .read(hrSelfRepositoryProvider)
          .applyLeave(leaveTypeId: _type!.leaveTypeId, fromDate: Dates.api(_from!), toDate: Dates.api(_to!), halfDay: _half && _sameDay, reason: _reason.text.trim());
      ref.invalidate(selfProfileProvider);
      if (!mounted) return;
      Toast.success(context, msg ?? 'Leave request sent for approval');
      context.pop(true);
    } on ApiException catch (ex) {
      if (mounted) setState(() => _errors = {...ex.fieldErrors, '_': ex.displayMessage});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(selfProfileProvider);
    return Scaffold(
      appBar: const AppTopBar(title: Text('Apply for leave')),
      body: AsyncView<SelfProfile>(
        value: async,
        onRetry: () => ref.invalidate(selfProfileProvider),
        builder: (p) => ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          children: [
            if (_errors['_'] != null) ...[
              AppCard(
                color: AppColors.dangerBg,
                borderColor: AppColors.dangerLine,
                child: Text(_errors['_']!, style: AppText.secondary.copyWith(color: AppColors.danger)),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            SectionCard(
              title: 'Leave type',
              children: [
                if (p.leaveBalances.isEmpty) const Text('No leave types are set up for you yet. Contact HR.', style: AppText.secondary),
                for (final b in p.leaveBalances)
                  InkWell(
                    borderRadius: AppRadius.control,
                    onTap: () => setState(() {
                      _type = b;
                      if (!b.allowHalfDay) _half = false;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                      child: Row(
                        children: [
                          Icon(
                            _type?.leaveTypeId == b.leaveTypeId ? AppIcons.radioOn : AppIcons.radioOff,
                            color: _type?.leaveTypeId == b.leaveTypeId ? AppColors.primary : AppColors.textTertiary,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(b.name, style: AppText.body),
                                Text('${b.isPaid ? 'Paid' : 'Unpaid'} · ${b.code}', style: AppText.caption),
                              ],
                            ),
                          ),
                          Text('${formatQty(b.requestable)} left', style: AppText.label.copyWith(color: b.requestable > 0 || b.allowNegative ? AppColors.textPrimary : AppColors.danger)),
                        ],
                      ),
                    ),
                  ),
                if (_errors['leaveTypeId'] != null) Text(_errors['leaveTypeId']!, style: AppText.caption.copyWith(color: AppColors.danger)),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            SectionCard(
              title: 'Dates',
              children: [
                const SizedBox(height: AppSpace.xs),
                DateField(
                  label: 'From',
                  required: true,
                  value: _from,
                  errorText: _errors['fromDate'],
                  onChanged: (d) => setState(() {
                    _from = d;
                    if (_to == null || (d != null && _to!.isBefore(d))) _to = d;
                  }),
                ),
                const SizedBox(height: AppSpace.lg),
                DateField(label: 'To', required: true, value: _to, firstDate: _from, errorText: _errors['toDate'], onChanged: (d) => setState(() => _to = d)),
                if (_sameDay && (_type?.allowHalfDay ?? true)) ...[
                  const SizedBox(height: AppSpace.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Half day', style: AppText.body),
                    value: _half,
                    onChanged: (v) => setState(() => _half = v),
                  ),
                ],
                const SizedBox(height: AppSpace.sm),
                const Text('Weekly offs and holidays inside the range are not counted.', style: AppText.caption),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            SectionCard(
              title: 'Reason',
              children: [AppTextField(controller: _reason, hint: 'Optional', maxLines: 4, minLines: 2, maxLength: 1000, textCapitalization: TextCapitalization.sentences)],
            ),
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        child: AppButton(label: 'Submit for approval', expand: true, loading: _busy, onPressed: _submit),
      ),
    );
  }
}
