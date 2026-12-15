import '../../features/ops/registry.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';

/// Web screens whose address differs from the app's. A record's id, when the
/// address carries one, is kept: `/hr/loans/<id>` → `/ops/hr-loans/<id>`.
const _screens = <String, String>{
  'hr/employees': '/ops/hr-employee-directory',
  'hr/attendance/requests': '/ops/hr-attendance-corrections',
  'hr/attendance/employee': '/hr/attendance/monthly',
  'hr/attendance/regularization': '/settings/attendance-regularization',
  'hr/attendance': '/hr/attendance/daily',
  'hr/me/attendance/requests': '/ops/my-corrections',
  'hr/leaves/balances': '/ops/hr-leave-balances',
  'hr/leaves': '/ops/hr-leaves',
  'hr/claims/settlement': '/ops/hr-claim-settlement',
  'hr/claims': '/ops/hr-claims',
  'hr/loans/requests': '/ops/hr-loan-requests',
  'hr/loans': '/ops/hr-loans',
  'hr/assets/allocation': '/ops/hr-asset-allocation',
  'hr/assets/return': '/ops/hr-asset-return',
  'hr/shifts/assign/employees': '/hr/assign/shiftEmployees',
  'hr/shifts/assign/contractors': '/hr/assign/shiftContractors',
  'hr/holidays/assign': '/hr/assign/holidays',
  'hr/payroll/variables': '/payroll-variables',
  'hr/payroll/holds': '/ops/hr-payroll-holds',
  'hr/payroll/arrears/day': '/ops/hr-arrears-day',
  'hr/payroll/arrears/increment': '/ops/hr-arrears-increment',
  'hr/payroll/arrears/da': '/ops/hr-arrears-da',
  'hr/payroll/fnf': '/ops/hr-fnf',
  'hr/payroll/approve': '/payroll-runs?status=DRAFT',
  'hr/payroll/disburse': '/payroll-runs?status=APPROVED',
  'hr/payroll/rollback': '/payroll-runs?status=APPROVED',
  'hr/payroll': '/payroll-runs',
  'hr/contract-labour/attendance/monthly': '/hr/attendance/labourMonthly',
  'hr/contract-labour/attendance': '/hr/attendance/labourDaily',
  'hr/contract-labour/payroll': '/ops/hr-labour-payroll',
  'hr/settings/payroll': '/settings/hr-payroll-settings',
  'hr/settings/pf': '/settings/hr-pf-settings',
  'hr/settings/esic': '/settings/hr-esic-settings',
  'document-prefixes': '/settings/numbering',
  'settings/financial-years': '/ops/financial-years',
};

final _objectId = RegExp(r'^[a-f\d]{24}$');

String? _mapped(List<String> seg, String query) {
  final exact = _screens[seg.join('/')];
  if (exact != null) return exact.startsWith('/ops/') ? '$exact$query' : exact;
  if (seg.length < 2 || !_objectId.hasMatch(seg.last)) return null;
  final parent = _screens[seg.sublist(0, seg.length - 1).join('/')];
  if (parent == '/payroll-runs') return '/payroll/${seg.last}';
  return parent != null && parent.startsWith('/ops/') ? '$parent/${seg.last}' : null;
}

/// The backend speaks in web paths: KPI drill-throughs
/// (`/sales-invoices?outstanding=true`), notification links
/// (`/approvals/queue?open=<id>`) and approval record links
/// (`/sales-orders/<id>`). This maps them onto the app's routes so every
/// figure and notice is tappable. Returns null when the app has no screen
/// for that path (the caller then says so instead of opening a dead end).
String? appRouteForWebHref(String? href) {
  if (href == null || href.isEmpty) return null;
  final uri = Uri.tryParse(href);
  if (uri == null) return null;
  final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  final query = uri.query.isEmpty ? '' : '?${uri.query}';
  if (seg.isEmpty) return '/home';

  final first = seg.first;
  final id = seg.length > 1 ? seg[1] : null;

  if (first == 'approvals' && id == 'groups') return '/ops/approval-groups';
  if (first == 'approvals') {
    final open = uri.queryParameters['open'];
    if (open != null && open.isNotEmpty) return '/approvals/request/$open';
    return '/approvals';
  }
  if (first == 'dashboard') return '/home';
  if (first == 'inventory') return '/stock';
  if (first == 'reports' && id != null) return '/reports/$id$query';
  if (first == 'reports') return '/reports';

  final mapped = _mapped(seg, query);
  if (mapped != null) return mapped;
  if (opModule(first) != null) return id != null && _objectId.hasMatch(id) ? '/ops/$first/$id' : '/ops/$first$query';
  if (first == 'settings') return id == null ? '/settings/business' : (FormCatalog.current.settings.containsKey(id) ? '/settings/$id' : null);

  if (DocTypes.byKey(first) != null) {
    return id != null && id != 'new' ? '/docs/$first/$id' : '/docs/$first$query';
  }
  if (PaymentTypes.byKey(first) != null) {
    return id != null && id != 'new' ? '/pay/$first/$id' : '/pay/$first$query';
  }
  if (Masters.byKey(first) != null) {
    return id != null && id != 'new' ? '/masters/$first/$id' : '/masters/$first$query';
  }

  if (first == 'hr' && seg.length > 1) {
    final rest = seg.sublist(1).join('/');
    const selfRoutes = {'me', 'me/attendance', 'me/leave', 'me/payslips', 'me/claims', 'me/advances', 'me/team', 'me/geofence'};
    if (selfRoutes.contains(rest)) return '/hr/$rest';
  }
  return null;
}
