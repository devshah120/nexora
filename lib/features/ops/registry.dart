import 'admin_ops.dart';
import 'directory_op.dart';
import 'finance_ops.dart';
import 'hr_ops.dart';
import 'op.dart';
import 'payroll_ops.dart';
import 'self_ops.dart';

/// Every described module, opened at `/ops/<key>`.
final opModules = <OpModule>[
  directoryOp, myCorrectionsOp, teamCorrectionsOp, //
  expensesOp, vouchersOp, stockAuditsOp, //
  leavesOp, leaveBalancesOp, correctionsOp, claimsOp, claimSettlementOp, loansOp, loanRequestsOp, assetAllocationOp, assetReturnOp, //
  holdsOp, dayArrearsOp, incrementArrearsOp, daArrearsOp, fnfOp, labourPayrollOp, //
  usersOp, rolesOp, approvalGroupsOp, financialYearsOp, activityOp, //
];

final _byKey = {for (final m in opModules) m.key: m};

OpModule? opModule(String key) => _byKey[key];
