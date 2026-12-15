
import '../../core/utils/json.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// The people directory. A person opens in `EmployeeScreen` (history, login),
/// not in the generic record screen.
final directoryOp = OpModule(
  key: 'hr-employee-directory',
  title: 'Employee Directory',
  singular: 'Employee',
  icon: AppIcons.contacts,
  anyOf: const ['hr-employee-directory.view'],
  list: '/api/hr/employees',
  paged: true,
  search: 'Search name, code or phone',
  keywords: 'people staff history login transfer promotion salary revision',
  filters: const [OpFilter('Current', {'scope': 'current'}), OpFilter('Left', {'scope': 'former'}), OpFilter('All', {'scope': 'all'})],
  row: (r) => OpRow(title: r.str('name'), subtitle: [r.str('designation'), r.str('department')].where((s) => s.isNotEmpty).join(' · '), meta: r.str('employeeCode'), status: r.str('employmentStatus')),
);
