import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/catalog.dart';
import '../../../shared/components/record_picker.dart';
import '../../approvals/data/approval_repository.dart';
import '../../approvals/data/record_approval.dart';
import '../../approvals/presentation/widgets/approval_widgets.dart';
import '../data/document_models.dart';
import '../data/document_repository.dart';
import 'document_hero.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/bars.dart';

class DocumentDetailScreen extends ConsumerStatefulWidget {
  const DocumentDetailScreen({super.key, required this.type, required this.id});
  final DocType type;
  final String id;

  @override
  ConsumerState<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen> {
  bool _changed = false;
  String? _busy;

  DocType get t => widget.type;

  void _reload() {
    ref.invalidate(documentProvider((t, widget.id)));
    ref.invalidate(recordApprovalProvider);
    ref.invalidate(approvalCountsProvider);
  }

  Future<void> _transition(DocumentRecord d, DocTransition tr) async {
    final repo = ref.read(documentRepositoryProvider);
    if (tr.requiresReason) {
      final ok = await noteActionSheet(
        context,
        title: '${tr.label} ${d.number}',
        actionLabel: tr.label,
        fieldLabel: 'Reason',
        minLength: 3,
        destructive: tr.intent == 'danger',
        message: tr.to == 'CANCELLED' ? 'Cancelling reverses any stock and ledger postings. It cannot be undone.' : null,
        onSubmit: (reason) async {
          final msg = await repo.transition(t, d.id, tr.to, reason: reason);
          if (mounted) Toast.success(context, msg ?? 'Done');
        },
      );
      if (ok) {
        _changed = true;
        _reload();
      }
      return;
    }
    final ok = await confirmSheet(context, title: '${tr.label}?', message: '${t.label} ${d.number}', confirmLabel: tr.label, destructive: tr.intent == 'danger');
    if (!ok) return;
    setState(() => _busy = tr.to);
    try {
      final msg = await repo.transition(t, d.id, tr.to);
      _changed = true;
      _reload();
      if (mounted) {
        final held = (msg ?? '').toLowerCase().contains('approval');
        held ? Toast.held(context, msg) : Toast.success(context, msg ?? 'Done');
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _convert(DocumentRecord d, DocType target) async {
    Map<String, dynamic> extra = const {};
    if (target.requiresWarehouse) {
      final wh = await pickRecord(context, resource: 'warehouses', title: 'Warehouse for the ${target.label.toLowerCase()}');
      if (wh == null) return;
      extra = {'warehouseId': wh.str('id')};
    }
    if (!mounted) return;
    final ok = await confirmSheet(
      context,
      title: 'Create ${target.label.toLowerCase()}?',
      message: 'From ${t.label.toLowerCase()} ${d.number}. Remaining quantities are carried over as a draft.',
      confirmLabel: 'Create',
    );
    if (!ok) return;
    setState(() => _busy = 'convert');
    try {
      final (newId, msg) = await ref.read(documentRepositoryProvider).convert(t, d.id, target.key, extra: extra);
      _changed = true;
      _reload();
      if (!mounted) return;
      Toast.success(context, msg ?? '${target.label} created');
      if (newId.isNotEmpty) await context.push('/docs/${target.key}/$newId');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _edit() async {
    if (await context.push<bool>('/docs/${t.key}/${widget.id}/edit') != true) return;
    _changed = true;
    _reload();
  }

  Future<void> _deleteDraft(DocumentRecord d) async {
    final ok = await confirmSheet(context, title: 'Delete draft ${d.number}?', message: 'Only drafts can be deleted. This cannot be undone.', confirmLabel: 'Delete draft', destructive: true);
    if (!ok) return;
    try {
      await ref.read(documentRepositoryProvider).deleteDraft(t, d.id);
      if (!mounted) return;
      Toast.success(context, 'Draft deleted');
      context.pop(true);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(documentProvider((t, widget.id)));
    final access = ref.watch(accessProvider);
    final d = async.value;

    final transitions = d == null ? <DocTransition>[] : d.transitions.where((tr) => tr.permission == null || access.can(tr.permission!)).toList();
    final converts = d == null || d.status == 'DRAFT' || d.status == 'CANCELLED'
        ? <DocType>[]
        : [
            for (final k in d.convertsTo)
              if (DocTypes.byKey(k) case final target? when access.can(target.createPermission)) target,
          ];
    final canDelete = d != null && d.status == 'DRAFT' && access.can(t.editPermission);

    final canEdit = d != null && d.canEdit && access.can(t.editPermission);
    final canCopy = d != null && access.can(t.createPermission);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: Text(d?.number ?? t.label),
          actions: [
            if (canEdit) IconButton(tooltip: 'Edit', icon: const Icon(AppIcons.edit), onPressed: _edit),
            if (converts.isNotEmpty || canDelete || canCopy)
              PopupMenuButton<String>(
                tooltip: 'More',
                icon: const Icon(AppIcons.moreVert),
                onSelected: (v) {
                  if (v == 'delete') {
                    _deleteDraft(d!);
                  } else if (v == 'copy') {
                    context.push('/docs/${t.key}/new?copyFrom=${widget.id}');
                  } else if (DocTypes.byKey(v) case final target?) {
                    _convert(d!, target);
                  }
                },
                itemBuilder: (_) => [
                  for (final c in converts) PopupMenuItem(value: c.key, child: Text('Create ${c.label.toLowerCase()}')),
                  if (canCopy) const PopupMenuItem(value: 'copy', child: Text('Copy to a new draft')),
                  if (canDelete)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete draft', style: TextStyle(color: AppColors.danger)),
                    ),
                ],
              ),
          ],
        ),
        body: AsyncView<DocumentRecord>(
          value: async,
          onRetry: _reload,
          builder: (d) => RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
              children: [
                DocumentHero(doc: d, type: t),
                if (d.status == 'PENDING_APPROVAL' || d.approvalMessage != null) ...[
                  const SizedBox(height: AppSpace.md),
                  _ApprovalPanel(type: t, doc: d),
                ] else ...[
                  _ApprovalPanel(type: t, doc: d, quiet: true),
                ],
                const SizedBox(height: AppSpace.md),
                _info(d),
                const SizedBox(height: AppSpace.md),
                _lines(d),
                const SizedBox(height: AppSpace.md),
                _totals(d),
                if (d.sourceDocuments.isNotEmpty) ...[const SizedBox(height: AppSpace.md), _related(d)],
                if (d.notes.isNotEmpty || d.terms.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  SectionCard(
                    title: 'Notes',
                    children: [
                      if (d.notes.isNotEmpty) Text(d.notes, style: AppText.body),
                      if (d.notes.isNotEmpty && d.terms.isNotEmpty) const SizedBox(height: AppSpace.md),
                      if (d.terms.isNotEmpty) Text(d.terms, style: AppText.secondary),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                SectionCard(
                  title: 'Record',
                  children: [
                    KeyValueRow('Created', Dates.dayTime(d.createdAt)),
                    KeyValueRow('Last updated', Dates.dayTime(d.updatedAt)),
                    if (d.cancellationReason.isNotEmpty) KeyValueRow('Cancellation reason', d.cancellationReason),
                  ],
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: transitions.isEmpty ? null : _actionBar(d!, transitions),
      ),
    );
  }

  Widget _info(DocumentRecord d) {
    return SectionCard(
      title: 'Details',
      children: [
        KeyValueRow('Date', Dates.day(d.date)),
        KeyValueRow(t.partyLabel, [d.partyName, if (d.partyCode.isNotEmpty) '(${d.partyCode})'].join(' ')),
        if (d.partyGstin.isNotEmpty) KeyValueRow('GSTIN', d.partyGstin),
        if (d.placeOfSupply.isNotEmpty || d.partyState.isNotEmpty) KeyValueRow('Place of supply', d.placeOfSupply.isNotEmpty ? d.placeOfSupply : d.partyState),
        KeyValueRow('Supply type', d.intraState ? 'Intra-state (CGST + SGST)' : 'Inter-state (IGST)'),
        if (d.dueDate != null) KeyValueRow('Due date', Dates.day(d.dueDate)),
        if (d.paymentStatus.isNotEmpty) KeyValueRow('Payment', statusLabel(d.paymentStatus)),
        if (d.paidAmount != null && !Money.isZero(d.paidAmount)) KeyValueRow('Paid', Money.format(d.paidAmount)),
        if (d.dueAmount != null && d.status != 'DRAFT') KeyValueRow('Balance due', Money.format(d.dueAmount), emphasize: !Money.isZero(d.dueAmount)),
      ],
    );
  }

  Widget _lines(DocumentRecord d) {
    final lines = d.lines;
    final tracksFulfilment = t.key == 'sales-orders' || t.key == 'purchase-orders';
    return SectionCard(
      title: 'Items (${lines.length})',
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.sm),
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(right: AppSpace.md, top: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.surfaceSunken, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '${i + 1}',
                        style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 11),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(lines[i].itemName, style: AppText.bodyStrong),
                          Text([lines[i].itemCode, if (lines[i].variant.isNotEmpty) lines[i].variant].join(' · '), style: AppText.caption),
                        ],
                      ),
                    ),
                    Text(Money.format(lines[i].lineTotal), style: AppText.figureSmall),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Text(
                    [
                      '${formatQty(lines[i].quantity)}${lines[i].unit.isNotEmpty ? ' ${lines[i].unit}' : ''} × ${Money.format(lines[i].rate)}',
                      if (!Money.isZero(lines[i].discountAmount)) 'Disc ${Money.format(lines[i].discountAmount)}',
                      'GST ${formatQty(lines[i].taxRate)}% ${Money.format(lines[i].tax)}',
                    ].join('  ·  '),
                    style: AppText.caption.copyWith(color: AppColors.textSecondary),
                  ),
                ),
                if (tracksFulfilment) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Text(
                      t.key == 'sales-orders'
                          ? 'Delivered ${formatQty(lines[i].delivered)} · Invoiced ${formatQty(lines[i].invoiced)} of ${formatQty(lines[i].quantity)}'
                          : 'Received ${formatQty(lines[i].delivered)} · Invoiced ${formatQty(lines[i].invoiced)} of ${formatQty(lines[i].quantity)}',
                      style: AppText.caption,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _totals(DocumentRecord d) {
    final x = d.totals;
    return SectionCard(
      title: 'Tax breakdown',
      children: [
        KeyValueRow('Subtotal', Money.format(x.subTotal)),
        if (!Money.isZero(x.discount)) KeyValueRow('Discount', '− ${Money.format(x.discount)}'),
        KeyValueRow('Taxable value', Money.format(x.taxable)),
        if (d.intraState) ...[KeyValueRow('CGST', Money.format(x.cgst)), KeyValueRow('SGST', Money.format(x.sgst))] else KeyValueRow('IGST', Money.format(x.igst)),
        if (!Money.isZero(x.shipping)) KeyValueRow('Shipping', Money.format(x.shipping)),
        if (!Money.isZero(x.roundOff)) KeyValueRow('Round off', Money.format(x.roundOff)),
        const Divider(height: AppSpace.lg),
        KeyValueRow('Grand total', Money.format(x.grandTotal), emphasize: true),
      ],
    );
  }

  Widget _related(DocumentRecord d) {
    return SectionCard(
      title: 'Related documents',
      children: [
        for (final s in d.sourceDocuments)
          Builder(
            builder: (context) {
              // ISourceDocument: { docType, docId, docNumber }. docType is the
              // registry key ("sales-orders") or its sequence name ("SALES_ORDER").
              final key = s.str('docType');
              final target = DocTypes.byKey(key) ?? DocTypes.all.where((x) => x.label.toUpperCase().replaceAll(' ', '_') == key.toUpperCase()).firstOrNull;
              final id = s.str('docId');
              return InkWell(
                onTap: target == null || id.isEmpty ? null : () => context.push('/docs/${target.key}/$id'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  child: Row(
                    children: [
                      Icon(target?.icon ?? AppIcons.link, size: 18, color: AppColors.textTertiary),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(child: Text('${target?.label ?? statusLabel(key)} ${s.str('docNumber')}', style: AppText.body)),
                      if (target != null) const Icon(AppIcons.chevronRight, size: 18, color: AppColors.textTertiary),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _actionBar(DocumentRecord d, List<DocTransition> transitions) {
    // Primary action last (rightmost), danger first; at most three buttons.
    final sorted = [...transitions]..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final shown = sorted.length > 3 ? sorted.sublist(sorted.length - 3) : sorted;
    return ActionBar(
      child: Row(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.sm),
            Expanded(
              child: switch (shown[i].intent) {
                'primary' => AppButton(label: shown[i].label, loading: _busy == shown[i].to, onPressed: () => _transition(d, shown[i])),
                'danger' => AppButton.secondary(label: shown[i].label, loading: _busy == shown[i].to, onPressed: () => _transition(d, shown[i])),
                _ => AppButton.secondary(label: shown[i].label, loading: _busy == shown[i].to, onPressed: () => _transition(d, shown[i])),
              },
            ),
          ],
        ],
      ),
    );
  }

  int _rank(DocTransition t) => switch (t.intent) {
    'danger' => 0,
    'neutral' => 1,
    _ => 2,
  };
}

/// The approval round behind a document, if the user is part of it.
class _ApprovalPanel extends ConsumerWidget {
  const _ApprovalPanel({required this.type, required this.doc, this.quiet = false});
  final DocType type;
  final DocumentRecord doc;

  /// Only render when an approval is found (documents not pending approval).
  final bool quiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recordApprovalProvider((type.key, doc.number, doc.id)));
    final r = async.value;
    if (r == null) {
      if (quiet) return const SizedBox.shrink();
      return AppCard(
        color: AppColors.warningBg,
        borderColor: AppColors.warningLine,
        child: Row(
          children: [
            const Icon(AppIcons.hourglass, color: AppColors.warning, size: 20),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(doc.approvalMessage ?? 'Waiting for approval. It can be posted once every stage approves.', style: AppText.secondary.copyWith(color: AppColors.warning)),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(top: quiet ? AppSpace.md : 0),
      child: AppCard(
        onTap: () => context.push('/approvals/request/${r.id}'),
        borderColor: r.canAct ? AppColors.primaryBorder : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('APPROVAL ${r.requestNo}'.trim(), style: AppText.overline)),
                ApprovalStatusBadge(r.displayStatus, dense: true),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            StageProgress(request: r),
            if (r.canAct) ...[
              const SizedBox(height: AppSpace.md),
              Text(
                'Your decision is needed. Tap to review.',
                style: AppText.label.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
