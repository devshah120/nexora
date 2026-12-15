import '../../../core/utils/json.dart';

/// A workflow step offered by the server (`TransitionRule` in workflows.ts).
class DocTransition {
  const DocTransition({required this.to, required this.label, required this.permission, required this.requiresReason, required this.intent});
  final String to;
  final String label;
  final String? permission;
  final bool requiresReason;

  /// primary | danger | neutral
  final String intent;

  factory DocTransition.fromJson(Json j) => DocTransition(
        to: j.str('to'),
        label: j.str('label', j.str('to')),
        permission: j.strOrNull('permission'),
        requiresReason: j.boolean('requiresReason'),
        intent: j.str('intent', 'neutral'),
      );
}

class DocLine {
  const DocLine(this.j);
  final Json j;
  String get itemName => j.str('itemName');
  String get itemCode => j.str('itemCode');
  String get variant => [j.str('size'), j.str('color')].where((s) => s.isNotEmpty).join(' / ');
  String get description => j.str('description');
  num get quantity => j.number('quantity');
  String get unit => j.str('unitName');
  String get rate => j.money('rate');
  num get discountPercent => j.number('discountPercent');
  String get discountAmount => j.money('discountAmount');
  num get taxRate => j.number('taxRatePercent');
  String get taxable => j.money('taxableAmount');
  String get tax => j.money('taxAmount');
  String get lineTotal => j.money('lineTotal');
  num get delivered => j.number('deliveredQty');
  num get invoiced => j.number('invoicedQty');
  num get returned => j.number('returnedQty');
}

class DocTotals {
  const DocTotals(this.j);
  final Json j;
  String get subTotal => j.money('subTotal');
  String get discount => j.money('totalDiscount');
  String get taxable => j.money('taxableAmount');
  String get cgst => j.money('cgstAmount');
  String get sgst => j.money('sgstAmount');
  String get igst => j.money('igstAmount');
  String get tax => j.money('totalTax');
  String get shipping => j.money('shippingCharge');
  String get roundOff => j.money('roundOff');
  String get grandTotal => j.money('grandTotal');
}

/// A sales or purchase document as serialized by `serializeDoc`
/// (ids as strings, Decimal128 as decimal strings, dates as ISO).
class DocumentRecord {
  const DocumentRecord(this.j, {required this.partyField});
  final Json j;
  final String partyField;

  String get id => j.str('id');
  String get number => j.str('documentNumber');
  DateTime? get date => j.date('documentDate');
  String get status => j.str('status');
  String get paymentStatus => j.str('paymentStatus');
  Json get party => j.obj(partyField);
  String get partyName => party.str('name');
  String get partyCode => party.str('code');
  String get partyGstin => party.str('gstin');
  String get partyState => party.str('state');
  String get partyPhone => party.str('phone');
  DocTotals get totals => DocTotals(j.obj('totals'));
  String get grandTotal => totals.grandTotal;
  String? get dueAmount => j.moneyOrNull('dueAmount');
  String? get paidAmount => j.moneyOrNull('paidAmount');
  DateTime? get dueDate => j.date('dueDate');
  bool get intraState => j.boolean('intraState', true);
  String get placeOfSupply => j.str('placeOfSupplyName');
  List<DocLine> get lines => j.list('lines').map(DocLine.new).toList();
  String get notes => j.str('notes');
  String get terms => j.str('termsAndConditions');
  String get cancellationReason => j.str('cancellationReason');
  List<Json> get sourceDocuments => j.list('sourceDocuments');
  List<DocTransition> get transitions => j.list('availableTransitions').map(DocTransition.fromJson).toList();
  bool get canEdit => j.boolean('canEdit');
  List<String> get convertsTo => j.strings('convertsTo');
  DateTime? get createdAt => j.date('createdAt');
  DateTime? get updatedAt => j.date('updatedAt');
  String? get approvalMessage => j.strOrNull('approvalMessage');
}
