import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/paged.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../shared/catalog.dart';

class PaymentRecord {
  const PaymentRecord(this.j);
  final Json j;
  String get id => j.str('id');
  String get number => j.str('documentNumber');
  DateTime? get date => j.date('documentDate');
  String get partyName => j.obj('party').str('name');
  String get partyCode => j.obj('party').str('code');
  String get mode => j.str('mode');
  String get referenceNumber => j.str('referenceNumber');
  DateTime? get referenceDate => j.date('referenceDate');
  String get notes => j.str('notes');
  String get amount => j.money('amount');
  String get allocated => j.money('allocatedAmount');
  String get unallocated => j.money('unallocatedAmount');
  List<Json> get allocations => j.list('allocations');
  String get status => j.str('status');
  String get cancellationReason => j.str('cancellationReason');
  DateTime? get createdAt => j.date('createdAt');
}

class OpenInvoice {
  const OpenInvoice(this.j);
  final Json j;
  String get id => j.str('id');
  String get number => j.str('documentNumber');
  DateTime? get date => j.date('documentDate');
  DateTime? get dueDate => j.date('dueDate');
  String get grandTotal => j.money('grandTotal');
  String get due => j.money('dueAmount');
}

/// `src/app/api/payments/[payType]/**` (receipts from customers, payments to
/// vendors). Allocation, ledger posting and invoice roll-ups are the server's.
class PaymentRepository {
  PaymentRepository(this._api);
  final ApiClient _api;

  Future<Paged<PaymentRecord>> list(PaymentType t, {int page = 1, String? query, String? mode, String? status, Map<String, String> extra = const {}}) async {
    final j = await _api.getJson('/api/payments/${t.key}', query: {...extra, 'page': page, 'pageSize': 20, 'query': query, 'mode': mode, 'status': status});
    return Paged.fromJson(j, PaymentRecord.new);
  }

  Future<PaymentRecord> get(PaymentType t, String id) async => PaymentRecord(await _api.getJson('/api/payments/${t.key}/$id'));

  Future<List<OpenInvoice>> outstanding(PaymentType t, String partyId) async {
    final j = await _api.getJson('/api/payments/${t.key}/outstanding', query: {'partyId': partyId});
    return j.list('items').map(OpenInvoice.new).toList();
  }

  /// Returns the API response so a 202 (held for approval) can be told apart.
  Future<ApiResponse> create(PaymentType t, Map<String, dynamic> body) => _api.post('/api/payments/${t.key}', body: body);

  Future<String?> cancel(PaymentType t, String id, String reason) async => (await _api.delete('/api/payments/${t.key}/$id?reason=${Uri.encodeQueryComponent(reason)}')).message;
}

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) => PaymentRepository(ref.watch(apiClientProvider)));

final paymentProvider = FutureProvider.autoDispose.family<PaymentRecord, (PaymentType, String)>((ref, k) => ref.watch(paymentRepositoryProvider).get(k.$1, k.$2));
