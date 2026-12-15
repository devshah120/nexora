
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../shared/forms/form_config.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// Expenses, journal vouchers and stock audits.

const _reason = FieldConfig('reason', 'Reason', FieldType.textarea, required: true, minLength: 3);

final expensesOp = OpModule(
  key: 'expenses',
  title: 'Expenses',
  singular: 'Expense',
  icon: AppIcons.payroll,
  anyOf: const ['expenses.view'],
  list: '/api/expenses',
  detail: (id) => '/api/expenses/$id',
  paged: true,
  search: 'Search number, payee or reference',
  filters: OpFilter.statuses(const ['POSTED', 'CANCELLED']),
  keywords: 'rent electricity spend bill',
  summary: (j) => 'Total ${Money.format(j.money('totalAmount'))}',
  row: (r) => OpRow(
    title: r.str('expenseAccountName'),
    subtitle: [r.str('expenseNumber'), r.str('payee')].where((s) => s.isNotEmpty).join(' · '),
    meta: Dates.day(r.date('expenseDate')),
    amount: r.money('totalAmount'),
    status: r.str('status') == 'POSTED' ? '' : r.str('status'),
  ),
  sections: (r) => [
    OpSection('Expense', rows: [
      ('Number', r.str('expenseNumber')),
      ('Date', Dates.day(r.date('expenseDate'))),
      ('Paid from', r.str('paidFromAccountName')),
      ('Mode', humanize(r.str('paymentMode'))),
      ('Reference', r.str('reference')),
      ('Amount before tax', Money.format(r.money('amount'))),
      ('GST rate', '${formatQty(r.number('taxRatePercent'))}%'),
      ('Notes', r.str('notes')),
      ('Cancelled because', r.str('cancellationReason')),
    ]),
  ],
  create: OpAction(
    'New expense',
    anyOf: const ['expenses.create'],
    fullScreen: true,
    submitLabel: 'Record expense',
    initial: (_) => {'expenseDate': todayKey()},
    form: (_) => const [
      SectionConfig('What it was for', [
        FieldConfig('expenseDate', 'Date', FieldType.date, required: true),
        FieldConfig('expenseAccountId', 'Expense head', FieldType.reference, required: true, reference: RefConfig('expense-accounts', labelField: 'label', url: '/api/expenses?options=1#expenseAccounts')),
        FieldConfig('payee', 'Paid to', FieldType.text),
        FieldConfig('amount', 'Amount before tax', FieldType.money, required: true),
        FieldConfig('taxRatePercent', 'GST %', FieldType.number, defaultValue: 0, hint: 'Claimed as input credit. Leave 0 when the bill has none.'),
        FieldConfig('interState', 'Bought from another state (IGST)', FieldType.checkbox),
      ]),
      SectionConfig('How it was paid', [
        FieldConfig('paidFromAccountId', 'Paid from', FieldType.reference, required: true, reference: RefConfig('money-accounts', labelField: 'label', url: '/api/expenses?options=1#paidFromAccounts')),
        FieldConfig('paymentMode', 'Mode', FieldType.select, required: true, defaultValue: 'CASH', options: [FieldOption('CASH', 'Cash'), FieldOption('BANK', 'Bank transfer'), FieldOption('UPI', 'UPI'), FieldOption('CARD', 'Card'), FieldOption('CHEQUE', 'Cheque')]),
        FieldConfig('reference', 'Bill or payment reference', FieldType.text),
        FieldConfig('notes', 'Notes', FieldType.textarea),
      ]),
    ],
    run: (api, _, v) => api.post('/api/expenses', body: v),
  ),
  actions: [
    OpAction(
      'Cancel expense',
      anyOf: const ['expenses.cancel'],
      danger: true,
      when: (r) => r.str('status') == 'POSTED',
      message: (_) => 'The ledger entry is reversed. The expense stays on record as cancelled.',
      form: (_) => oneSection(const [_reason]),
      run: (api, r, v) => api.post('/api/expenses/${r.str('id')}', body: v),
    ),
  ],
);

final vouchersOp = OpModule(
  key: 'account-vouchers',
  title: 'Journal Vouchers',
  singular: 'Voucher',
  icon: AppIcons.ledger,
  anyOf: const ['vouchers.view'],
  list: '/api/vouchers',
  detail: (id) => '/api/vouchers/$id',
  paged: true,
  search: 'Search number or narration',
  filters: const [OpFilter('All', {}), OpFilter('Manual', {'source': 'MANUAL'}), OpFilter('Automatic', {'source': 'SYSTEM'}), OpFilter('Cancelled', {'status': 'CANCELLED'})],
  keywords: 'journal entry debit credit contra',
  row: (r) => OpRow(
    title: r.str('voucherNumber'),
    subtitle: r.str('narration').isEmpty ? humanize(r.str('voucherType')) : r.str('narration'),
    meta: [Dates.day(r.date('voucherDate')), r.str('sourceNumber')].where((s) => s.isNotEmpty).join(' · '),
    amount: r.money('totalDebit'),
    status: r.str('status') == 'POSTED' ? '' : r.str('status'),
  ),
  sections: (r) => [
    OpSection('Voucher', rows: [('Type', humanize(r.str('voucherType'))), ('Reference', r.str('referenceNumber')), ('From', r.str('sourceNumber')), ('Narration', r.str('narration')), ('Cancelled because', r.str('cancellationReason'))]),
    OpSection('Entries', lines: [
      for (final l in r.list('lines'))
        OpLine(
          l.str('accountName'),
          detail: [l.str('accountCode'), Money.isZero(l.money('debit')) ? 'Credit' : 'Debit', l.str('narration')].where((s) => s.isNotEmpty).join(' · '),
          amount: Money.isZero(l.money('debit')) ? l.money('credit') : l.money('debit'),
        ),
    ]),
  ],
  create: OpAction(
    'New voucher',
    anyOf: const ['vouchers.create'],
    fullScreen: true,
    submitLabel: 'Post voucher',
    message: (_) => 'Total debit must equal total credit. Each line is one or the other.',
    initial: (_) => {'voucherDate': todayKey()},
    form: (_) => [
      SectionConfig('Voucher', [
        const FieldConfig('voucherDate', 'Date', FieldType.date, required: true),
        FieldConfig('voucherType', 'Type', FieldType.select, required: true, defaultValue: 'JOURNAL', options: optionsOf(const ['JOURNAL', 'PAYMENT', 'RECEIPT', 'CONTRA'])),
        const FieldConfig('referenceNumber', 'Reference', FieldType.text),
        const FieldConfig('narration', 'Narration', FieldType.textarea),
      ]),
      const SectionConfig('Entries', [
        FieldConfig('lines', 'Entries', FieldType.lines, required: true, addLabel: 'Add entry', columns: [
          LineColumn('accountId', 'Account', 'reference', required: true, reference: RefConfig('chart-of-accounts', detailField: 'code')),
          LineColumn('debit', 'Debit', 'money'),
          LineColumn('credit', 'Credit', 'money'),
          LineColumn('narration', 'Note', 'text'),
        ]),
      ]),
    ],
    run: (api, _, v) => api.post('/api/vouchers', body: v),
  ),
  actions: [
    OpAction(
      'Cancel voucher',
      anyOf: const ['vouchers.cancel'],
      danger: true,
      when: (r) => r.str('status') == 'POSTED' && !r.boolean('isSystemGenerated'),
      message: (_) => 'A reversing entry is posted. The voucher stays on record as cancelled.',
      form: (_) => oneSection(const [_reason]),
      run: (api, r, v) => api.delete('/api/vouchers/${r.str('id')}', query: v),
    ),
  ],
);

const _stockLine = [
  LineColumn('itemId', 'Product', 'reference', required: true, reference: RefConfig('items')),
  LineColumn('variantSku', 'Size / colour', 'variant', itemColumn: 'itemId'),
];

final stockAuditsOp = OpModule(
  key: 'stock-adjustments',
  title: 'Stock Audits',
  singular: 'Stock Audit',
  icon: AppIcons.approvals,
  anyOf: const ['stock-adjustments.view'],
  list: '/api/stock/stock-adjustments',
  detail: (id) => '/api/stock/stock-adjustments/$id',
  paged: true,
  search: 'Search number',
  filters: OpFilter.statuses(const ['POSTED', 'CANCELLED']),
  keywords: 'stock adjustment physical count damage wastage correction',
  row: (r) => OpRow(
    title: r.str('documentNumber'),
    subtitle: humanize(r.str('reason')),
    meta: '${Dates.day(r.date('documentDate'))} · ${r.list('lines').length} item(s)',
    amount: r.money('totalValueChange'),
    status: r.str('status') == 'POSTED' ? '' : r.str('status'),
  ),
  sections: (r) => [
    OpSection('Audit', rows: [('Reason', humanize(r.str('reason'))), ('Notes', r.str('notes')), ('Cancelled because', r.str('cancellationReason'))]),
    OpSection('Counted', lines: [
      for (final l in r.list('lines'))
        OpLine(
          [l.str('itemName'), l.str('variantSku')].where((s) => s.isNotEmpty).join(' · '),
          detail: 'Was ${formatQty(l.number('systemQuantity'))}, counted ${formatQty(l.number('countedQuantity'))} (${l.number('differenceQuantity') > 0 ? '+' : ''}${formatQty(l.number('differenceQuantity'))})${l.str('note').isEmpty ? '' : ' · ${l.str('note')}'}',
          amount: l.money('valueChange'),
        ),
    ]),
  ],
  create: OpAction(
    'New audit',
    anyOf: const ['stock-adjustments.create'],
    fullScreen: true,
    submitLabel: 'Post audit',
    message: (_) => 'Enter what is physically there. Stock is set to the counted quantity.',
    initial: (_) => {'documentDate': todayKey()},
    form: (_) => [
      SectionConfig('Audit', [
        const FieldConfig('documentDate', 'Date', FieldType.date, required: true),
        const FieldConfig('warehouseId', 'Warehouse', FieldType.reference, required: true, reference: RefConfig('warehouses')),
        FieldConfig('reason', 'Reason', FieldType.select, required: true, defaultValue: 'PHYSICAL_COUNT', options: optionsOf(const ['PHYSICAL_COUNT', 'DAMAGE', 'WASTAGE', 'OPENING_STOCK', 'CORRECTION'])),
        const FieldConfig('notes', 'Notes', FieldType.textarea),
      ]),
      const SectionConfig('Counted stock', [
        FieldConfig('lines', 'Products', FieldType.lines, required: true, addLabel: 'Add product', columns: [..._stockLine, LineColumn('countedQuantity', 'Counted', 'number', required: true, defaultValue: 0), LineColumn('note', 'Note', 'text')]),
      ]),
    ],
    run: (api, _, v) => api.post('/api/stock/stock-adjustments', body: v),
  ),
  actions: [
    OpAction(
      'Cancel audit',
      anyOf: const ['stock-adjustments.cancel'],
      danger: true,
      when: (r) => r.str('status') == 'POSTED',
      message: (_) => 'The stock change is reversed.',
      form: (_) => oneSection(const [_reason]),
      run: (api, r, v) => api.delete('/api/stock/stock-adjustments/${r.str('id')}', query: v),
    ),
  ],
);
