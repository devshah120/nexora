import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/providers.dart';
import 'package:nexora/core/theme/app_theme.dart';
import 'package:nexora/features/dashboard/data/hr_dashboard.dart';
import 'package:nexora/features/dashboard/presentation/hr_pulse.dart';

import '../helpers.dart';

void main() {
  // Shape of hrDashboard() in src/lib/hr/insights.ts.
  const data = HrDashboardData({
    'today': '2026-11-29',
    'headcount': 42,
    'maxEmployees': 50,
    'joinersThisMonth': 3,
    'exitsThisMonth': 1,
    'attendanceToday': {'marked': 36, 'present': 31, 'halfDay': 2, 'absent': 1, 'onLeave': 2, 'unmarked': 6},
    'pendingLeaves': {
      'count': 4,
      'items': [
        {'id': 'l1', 'leaveNumber': 'LV-1', 'employeeName': 'Priya Shah', 'leaveType': 'CL', 'fromDate': '2026-12-01', 'toDate': '2026-12-02', 'days': 2},
      ],
    },
    'onLeaveToday': ['Ravi Patel', 'Meena Joshi'],
    'pendingClaims': {'count': 3, 'amount': '12450.00'},
    'pendingCorrections': 2,
    'latestPayroll': {'id': 'p1', 'runNumber': 'PR-1', 'period': 'October 2026', 'status': 'APPROVED', 'totalNet': '1245000.00', 'totalGross': '1480000.00', 'employeeCount': 41},
    'payrollTrend': [
      {'period': 'Sep 26', 'gross': '1450000.00', 'net': '1220000.00'},
      {'period': 'Oct 26', 'gross': '1480000.00', 'net': '1245000.00'},
    ],
    'departments': [
      {'name': 'Production', 'count': 24},
      {'name': 'Sales', 'count': 10},
    ],
    'celebrations': [
      {'kind': 'BIRTHDAY', 'name': 'Asha', 'date': '2026-12-03', 'years': 30, 'employeeId': 'e1'},
      {'kind': 'ANNIVERSARY', 'name': 'Ravi', 'date': '2026-12-10', 'years': 5, 'employeeId': 'e2'},
    ],
    'holidays': [
      {'name': 'Christmas', 'date': '2026-12-25'},
    ],
    'announcements': [
      {'id': 'a1', 'title': 'Year-end party', 'message': 'Friday 6 pm at the factory canteen.', 'publishDate': '2026-11-28', 'pinned': true},
    ],
  });

  testWidgets('renders the HR dashboard without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(testApi()),
        secureStoreProvider.overrideWithValue(MemoryStore()),
        hrDashboardProvider.overrideWith((ref) async => data),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: SingleChildScrollView(child: HrPulse()))),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Headcount'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('of 50 in plan'), findsOneWidget);
    expect(find.text('Payroll · October 2026'), findsOneWidget);
    expect(find.text('₹12,45,000.00'), findsOneWidget);
    expect(find.text('Leave requests waiting'), findsOneWidget);
    expect(find.text('Asha’s birthday'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
