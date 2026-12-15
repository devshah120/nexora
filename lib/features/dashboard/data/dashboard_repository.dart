import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import 'dashboard_models.dart';

/// `GET /api/analytics/dashboard?period=` (Business Pulse). Every figure is
/// computed server-side from the ledger, scoped to the caller's business.
final dashboardProvider = FutureProvider.autoDispose.family<DashboardData, DashPeriod>((ref, period) async {
  final j = await ref.watch(apiClientProvider).getJson('/api/analytics/dashboard', query: {'period': period.key});
  return DashboardData.fromJson(j);
});
