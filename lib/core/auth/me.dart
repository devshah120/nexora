import '../permissions/access.dart';
import '../utils/json.dart';

/// `GET /api/auth/me`: who is signed in, what they may do, and the workspace.
class Me {
  const Me({
    required this.id,
    required this.name,
    required this.email,
    required this.businessId,
    required this.roleName,
    required this.access,
    required this.employeeId,
    required this.directReports,
    required this.mustChangePassword,
    required this.stale,
    required this.business,
    required this.financialYear,
  });

  final String id;
  final String name;
  final String email;
  final String businessId;
  final String roleName;
  final Access access;
  final String? employeeId;
  final int directReports;
  final bool mustChangePassword;

  /// The token predates a role/permission/product change; refresh and reload.
  final bool stale;
  final BusinessInfo? business;
  final FinancialYearInfo? financialYear;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
  bool get isEmployee => employeeId != null;

  factory Me.fromJson(Json j) {
    final role = j.objOrNull('role');
    final biz = j.objOrNull('business');
    final fy = j.objOrNull('financialYear');
    return Me(
      id: j.str('id'),
      name: j.str('name'),
      email: j.str('email'),
      businessId: j.str('businessId'),
      roleName: role?.str('name') ?? '',
      access: Access(permissions: j.strings('permissions').toSet(), products: (j.strings('products').isEmpty ? ['ERP'] : j.strings('products')).toSet()),
      employeeId: j.strOrNull('employeeId'),
      directReports: j.integer('directReports'),
      mustChangePassword: j.boolean('mustChangePassword'),
      stale: j.boolean('stale'),
      business: biz == null ? null : BusinessInfo.fromJson(biz),
      financialYear: fy == null ? null : FinancialYearInfo.fromJson(fy),
    );
  }
}

class BusinessInfo {
  const BusinessInfo({required this.name, required this.currency, required this.state, required this.gstin, required this.city, required this.plan, required this.subscriptionEndsAt});
  final String name;
  final String currency;
  final String state;
  final String gstin;
  final String city;
  final String? plan;
  final DateTime? subscriptionEndsAt;

  factory BusinessInfo.fromJson(Json j) => BusinessInfo(
        name: j.str('name'),
        currency: j.str('currency', 'INR'),
        state: j.str('state'),
        gstin: j.str('gstin'),
        city: j.str('city'),
        plan: j.strOrNull('plan'),
        subscriptionEndsAt: j.date('subscriptionEndsAt'),
      );
}

class FinancialYearInfo {
  const FinancialYearInfo({required this.label, required this.start, required this.end});
  final String label;
  final DateTime? start;
  final DateTime? end;

  factory FinancialYearInfo.fromJson(Json j) => FinancialYearInfo(label: j.str('label'), start: j.date('startDate'), end: j.date('endDate'));
}
