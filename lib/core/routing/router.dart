import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/geofence/presentation/geofence_screen.dart';
import '../../features/approvals/presentation/approval_detail_screen.dart';
import '../../features/approvals/presentation/approvals_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/dashboard/presentation/home_screen.dart';
import '../../features/documents/presentation/document_detail_screen.dart';
import '../../features/documents/presentation/document_form_screen.dart';
import '../../features/documents/presentation/document_list_screen.dart';
import '../../features/erp/modules_screen.dart';
import '../../features/hr/presentation/apply_leave_screen.dart';
import '../../features/hr/presentation/attendance_sheet_screen.dart';
import '../../features/hr/presentation/employee_screen.dart';
import '../../features/hr/presentation/my_advances_screen.dart';
import '../../features/hr/presentation/my_attendance_screen.dart';
import '../../features/hr/presentation/my_claims_screen.dart';
import '../../features/hr/presentation/my_leave_screen.dart';
import '../../features/hr/presentation/my_payslips_screen.dart';
import '../../features/hr/presentation/my_workspace_screen.dart';
import '../../features/hr/presentation/team_screen.dart';
import '../../features/inventory/scanner_screen.dart';
import '../../features/inventory/stock_screen.dart';
import '../../features/masters/master_detail_screen.dart';
import '../../features/masters/master_form_screen.dart';
import '../../features/masters/master_list_screen.dart';
import '../../features/location/location_gate.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/onboarding_state.dart';
import '../../features/ops/directory_op.dart';
import '../../features/ops/op.dart';
import '../../features/ops/op_screens.dart';
import '../../features/ops/registry.dart';
import '../../features/payments/payment_detail_screen.dart';
import '../../features/payments/payment_form_screen.dart';
import '../../features/payments/payment_list_screen.dart';
import '../../features/payroll/payroll_run_screen.dart';
import '../../features/payroll/payroll_screen.dart';
import '../../features/payroll/variable_pay_screen.dart';
import '../../features/pos/pos_bills_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/reports/report_catalog_screen.dart';
import '../../features/reports/report_screen.dart';
import '../../features/settings/settings_screens.dart';
import '../../features/shell/app_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';
import '../auth/session.dart';
import '../utils/json.dart';
import '../widgets/states.dart';
import '../theme/app_icons.dart';
import '../widgets/bars.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Routes reachable without a session.
const _publicPaths = {'/login', '/forgot-password', '/reset-password', '/onboarding'};

/// Bridges Riverpod session changes to go_router's refresh.
class _SessionListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _SessionListenable();
  ref.listen(sessionProvider, (_, _) => listenable.ping());
  ref.listen(locationGateProvider, (_, _) => listenable.ping());
  ref.onDispose(listenable.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: listenable,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.matchedLocation;
      final isPublic = _publicPaths.contains(path);

      switch (session) {
        case SessionUnknown():
          return path == '/splash' ? null : '/splash';
        case SessionUnreachable():
          return path == '/splash' ? null : '/splash';
        case SignedOut():
          if (isPublic) return null;
          return ref.read(onboardedProvider) ? '/login' : '/onboarding';
        case SignedIn(:final me):
          if (me.mustChangePassword) return path == '/change-password' ? null : '/change-password';
          // Location first: nothing else opens until it is on.
          if (needsLocation(me) && !(ref.read(locationGateProvider)?.ok ?? false)) return path == '/location-required' ? null : '/location-required';
          if (isPublic || path == '/splash' || path == '/location-required') return '/home';
          return null;
      }
    },
    errorBuilder: (context, state) => const Scaffold(
      appBar: AppTopBar(),
      body: EmptyState(icon: AppIcons.notFound, title: 'Screen not found', message: "This link doesn't lead anywhere in the app."),
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/location-required', builder: (_, _) => const LocationRequiredScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (_, s) => ResetPasswordScreen(email: s.uri.queryParameters['email'] ?? '')),
      GoRoute(path: '/change-password', builder: (_, _) => const ChangePasswordScreen()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/modules', builder: (_, _) => const ModulesScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/approvals', builder: (_, s) => ApprovalsScreen(initialScope: s.uri.queryParameters['scope']))]),
          // Payroll replaced Notifications as a tab; the bell lives in Home's header.
          StatefulShellBranch(routes: [GoRoute(path: '/payroll', builder: (_, _) => const PayrollScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),

      // Full-screen routes pushed over the tabs.
      GoRoute(path: '/approvals/request/:id', builder: (_, s) => ApprovalDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/payroll/:id', builder: (_, s) => PayrollRunScreen(id: s.pathParameters['id']!)),

      GoRoute(
        path: '/docs/:type',
        builder: (_, s) => _withDocType(s, (t) => DocumentListScreen(type: t, initialQuery: s.uri.queryParameters)),
        routes: [
          GoRoute(path: 'new', builder: (_, s) => _withDocType(s, (t) => DocumentFormScreen(type: t, copyFrom: s.uri.queryParameters['copyFrom']))),
          GoRoute(
            path: ':id',
            builder: (_, s) => _withDocType(s, (t) => DocumentDetailScreen(type: t, id: s.pathParameters['id']!)),
            routes: [GoRoute(path: 'edit', builder: (_, s) => _withDocType(s, (t) => DocumentFormScreen(type: t, id: s.pathParameters['id'])))],
          ),
        ],
      ),
      GoRoute(
        path: '/masters/:resource',
        builder: (_, s) => _withMaster(s, (m) => MasterListScreen(type: m)),
        routes: [
          GoRoute(path: 'new', builder: (_, s) => _withMaster(s, (m) => MasterFormScreen(type: m, copyFrom: s.uri.queryParameters['copyFrom']))),
          GoRoute(
            path: ':id',
            builder: (_, s) => _withMaster(s, (m) => MasterDetailScreen(type: m, id: s.pathParameters['id']!)),
            routes: [GoRoute(path: 'edit', builder: (_, s) => _withMaster(s, (m) => MasterFormScreen(type: m, id: s.pathParameters['id'])))],
          ),
        ],
      ),
      GoRoute(
        path: '/pay/:type',
        builder: (_, s) => _withPayType(s, (t) => PaymentListScreen(type: t, initialQuery: s.uri.queryParameters)),
        routes: [
          GoRoute(path: 'new', builder: (_, s) => _withPayType(s, (t) => PaymentFormScreen(type: t))),
          GoRoute(path: ':id', builder: (_, s) => _withPayType(s, (t) => PaymentDetailScreen(type: t, id: s.pathParameters['id']!))),
        ],
      ),
      GoRoute(
        path: '/reports',
        builder: (_, _) => const ReportCatalogScreen(),
        routes: [GoRoute(path: ':key', builder: (_, s) => ReportScreen(reportKey: s.pathParameters['key']!, initialQuery: s.uri.queryParameters))],
      ),
      GoRoute(path: '/stock', builder: (_, s) => StockScreen(initialFilter: s.uri.queryParameters['stockFilter'])),
      GoRoute(path: '/scan', builder: (_, _) => const ScannerScreen()),
      GoRoute(path: '/pos/bills', builder: (_, _) => const PosBillsScreen()),

      GoRoute(
        path: '/ops/:module',
        builder: (_, s) => _withOp(s, (m) => OpListScreen(module: m, initialQuery: s.uri.queryParameters)),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, s) => _withOp(s, (m) {
              final id = s.pathParameters['id']!;
              return m == directoryOp ? EmployeeScreen(id: id) : OpDetailScreen(module: m, id: id, row: s.extra is Map ? asJson(s.extra) : null);
            }),
          ),
        ],
      ),
      GoRoute(path: '/settings/business', builder: (_, _) => const BusinessProfileScreen()),
      GoRoute(path: '/settings/numbering', builder: (_, _) => const NumberingScreen()),
      GoRoute(
        path: '/settings/:section',
        builder: (_, s) {
          final form = FormCatalog.current.settings[s.pathParameters['section']];
          return form == null ? _unknown('setting') : SettingsSectionScreen(form: form);
        },
      ),
      GoRoute(path: '/payroll-runs', builder: (_, s) => PayrollScreen(initialStatus: s.uri.queryParameters['status'] ?? '')),
      GoRoute(path: '/payroll-variables', builder: (_, _) => const VariablePayScreen()),
      GoRoute(path: '/hr/employees/:id', builder: (_, s) => EmployeeScreen(id: s.pathParameters['id']!)),
      for (final k in AttendanceKind.values) GoRoute(path: '/hr/attendance/${k.name}', builder: (_, _) => AttendanceSheetScreen(kind: k)),
      for (final k in AssignKind.values) GoRoute(path: '/hr/assign/${k.name}', builder: (_, _) => AssignScreen(kind: k)),

      GoRoute(path: '/hr/me', builder: (_, _) => const MyWorkspaceScreen()),
      GoRoute(path: '/hr/me/attendance', builder: (_, _) => const MyAttendanceScreen()),
      GoRoute(path: '/hr/me/leave', builder: (_, _) => const MyLeaveScreen(), routes: [GoRoute(path: 'apply', builder: (_, _) => const ApplyLeaveScreen())]),
      GoRoute(path: '/hr/me/payslips', builder: (_, _) => const MyPayslipsScreen()),
      GoRoute(path: '/hr/me/claims', builder: (_, _) => const MyClaimsScreen()),
      GoRoute(path: '/hr/me/advances', builder: (_, _) => const MyAdvancesScreen()),
      GoRoute(path: '/hr/me/team', builder: (_, _) => const TeamScreen()),
      GoRoute(path: '/hr/me/geofence', builder: (_, _) => const GeofenceScreen()),
    ],
  );
});

Widget _unknown(String what) => Scaffold(appBar: const AppTopBar(), body: EmptyState(icon: AppIcons.help, title: 'Unknown $what'));

Widget _withDocType(GoRouterState s, Widget Function(DocType) build) {
  final t = DocTypes.byKey(s.pathParameters['type'] ?? '');
  return t == null ? _unknown('document type') : build(t);
}

Widget _withMaster(GoRouterState s, Widget Function(MasterType) build) {
  final m = Masters.byKey(s.pathParameters['resource'] ?? '');
  return m == null ? _unknown('record type') : build(m);
}

Widget _withPayType(GoRouterState s, Widget Function(PaymentType) build) {
  final t = PaymentTypes.byKey(s.pathParameters['type'] ?? '');
  return t == null ? _unknown('payment type') : build(t);
}

Widget _withOp(GoRouterState s, Widget Function(OpModule) build) {
  final m = opModule(s.pathParameters['module'] ?? '');
  return m == null ? _unknown('module') : build(m);
}
