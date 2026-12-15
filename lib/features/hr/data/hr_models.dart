import '../../../core/utils/json.dart';

/// Shapes of `src/app/api/hr/self/**` (src/lib/hr/people.ts, attendance.ts,
/// leave.ts, money.ts, payroll.ts).

class LeaveBalance {
  const LeaveBalance({required this.leaveTypeId, required this.code, required this.name, required this.isPaid, required this.allowHalfDay, required this.allowNegative, required this.allocated, required this.carriedForward, required this.used, required this.pending, required this.available, required this.prorated});
  final String leaveTypeId;
  final String code;
  final String name;
  final bool isPaid;
  final bool allowHalfDay;
  final bool allowNegative;
  final num allocated;
  final num carriedForward;
  final num used;
  final num pending;
  final num available;
  final bool prorated;

  /// What can still be requested after pending requests (the server checks this too).
  num get requestable => available - pending;
  num get entitled => allocated + carriedForward;

  factory LeaveBalance.fromJson(Json j) => LeaveBalance(
        leaveTypeId: j.str('leaveTypeId'),
        code: j.str('code'),
        name: j.str('name'),
        isPaid: j.boolean('isPaid', true),
        allowHalfDay: j.boolean('allowHalfDay', true),
        allowNegative: j.boolean('allowNegative'),
        allocated: j.number('allocated'),
        carriedForward: j.number('carriedForward'),
        used: j.number('used'),
        pending: j.number('pending'),
        available: j.number('available'),
        prorated: j.boolean('prorated'),
      );
}

class SelfProfile {
  const SelfProfile({required this.employee, required this.company, required this.leaveBalances, required this.announcements, required this.holidays});
  final SelfEmployee employee;
  final String company;
  final List<LeaveBalance> leaveBalances;
  final List<Announcement> announcements;
  final List<HolidayItem> holidays;

  factory SelfProfile.fromJson(Json j) => SelfProfile(
        employee: SelfEmployee.fromJson(j.obj('employee')),
        company: j.str('company'),
        leaveBalances: j.list('leaveBalances').map(LeaveBalance.fromJson).toList(),
        announcements: j.list('announcements').map(Announcement.fromJson).toList(),
        holidays: j.list('holidays').map(HolidayItem.fromJson).toList(),
      );
}

class SelfEmployee {
  const SelfEmployee({required this.id, required this.code, required this.name, required this.department, required this.designation, required this.manager, required this.dateOfJoining, required this.workEmail, required this.phone, required this.bankAccount, required this.pan, required this.uan});
  final String id;
  final String code;
  final String name;
  final String department;
  final String designation;
  final String manager;
  final DateTime? dateOfJoining;
  final String workEmail;
  final String phone;

  /// Already masked by the server (••••1234).
  final String bankAccount;
  final String pan;
  final String uan;

  factory SelfEmployee.fromJson(Json j) => SelfEmployee(
        id: j.str('id'),
        code: j.str('employeeCode'),
        name: j.str('name'),
        department: j.str('department'),
        designation: j.str('designation'),
        manager: j.str('manager'),
        dateOfJoining: j.date('dateOfJoining'),
        workEmail: j.str('workEmail'),
        phone: j.str('phone'),
        bankAccount: j.str('bankAccountNumber'),
        pan: j.str('panNumber'),
        uan: j.str('uanNumber'),
      );
}

class Announcement {
  const Announcement({required this.id, required this.title, required this.message, required this.publishDate, required this.pinned});
  final String id;
  final String title;
  final String message;
  final String publishDate;
  final bool pinned;
  factory Announcement.fromJson(Json j) => Announcement(id: j.str('id'), title: j.str('title'), message: j.str('message'), publishDate: j.str('publishDate'), pinned: j.boolean('pinned'));
}

class HolidayItem {
  const HolidayItem({required this.name, required this.date, required this.type});
  final String name;
  final String date;
  final String type;
  factory HolidayItem.fromJson(Json j) => HolidayItem(name: j.str('name'), date: j.str('date'), type: j.str('holidayType'));
}

class TodayAttendance {
  const TodayAttendance({required this.date, required this.checkIn, required this.checkOut, required this.status, required this.shiftName, required this.shiftStart, required this.shiftEnd});
  final String date;
  final String checkIn;
  final String checkOut;
  final String? status;
  final String shiftName;
  final String shiftStart;
  final String shiftEnd;

  bool get checkedIn => checkIn.isNotEmpty;
  bool get checkedOut => checkOut.isNotEmpty;

  factory TodayAttendance.fromJson(Json j) {
    final shift = j.obj('shift');
    return TodayAttendance(
      date: j.str('date'),
      checkIn: j.str('checkIn'),
      checkOut: j.str('checkOut'),
      status: j.strOrNull('status'),
      shiftName: shift.str('name'),
      shiftStart: shift.str('startTime'),
      shiftEnd: shift.str('endTime'),
    );
  }
}

class AttendanceDay {
  const AttendanceDay({required this.date, required this.day, required this.weekday, required this.code, required this.checkIn, required this.checkOut, required this.holiday});
  final String date;
  final int day;

  /// 0 = Sunday (JS getUTCDay).
  final int weekday;

  /// P, OD, A, HD, L, LOP, H, WO, ? (unmarked working day), - / '' (not counted).
  final String code;
  final String checkIn;
  final String checkOut;
  final String? holiday;

  factory AttendanceDay.fromJson(Json j) {
    final h = j['holiday'];
    return AttendanceDay(
      date: j.str('date'),
      day: j.integer('day'),
      weekday: j.integer('weekday'),
      code: j.str('code'),
      checkIn: j.str('checkIn'),
      checkOut: j.str('checkOut'),
      holiday: h is String ? h : (h is Map ? asJson(h).str('name') : null),
    );
  }
}

class MonthAttendance {
  const MonthAttendance({required this.today, required this.days, required this.summary, required this.pendingLeaves});
  final TodayAttendance today;
  final List<AttendanceDay> days;
  final Json summary;
  final int pendingLeaves;

  factory MonthAttendance.fromJson(Json j) => MonthAttendance(
        today: TodayAttendance.fromJson(j.obj('today')),
        days: j.list('days').map(AttendanceDay.fromJson).toList(),
        summary: j.obj('summary'),
        pendingLeaves: j['pendingLeaves'] is List ? j.list('pendingLeaves').length : j.integer('pendingLeaves'),
      );
}

class LeaveRow {
  const LeaveRow({required this.id, required this.number, required this.employeeName, required this.employeeCode, required this.department, required this.leaveType, required this.fromDate, required this.toDate, required this.halfDay, required this.days, required this.reason, required this.status, required this.decisionNote, required this.decidedAt, required this.decidable, required this.createdAt});
  final String id;
  final String number;
  final String employeeName;
  final String employeeCode;
  final String department;
  final String leaveType;
  final String fromDate;
  final String toDate;
  final bool halfDay;
  final num days;
  final String reason;
  final String status;
  final String decisionNote;
  final DateTime? decidedAt;

  /// The server's answer to "may this viewer approve or reject it?".
  final bool decidable;
  final DateTime? createdAt;

  factory LeaveRow.fromJson(Json j) => LeaveRow(
        id: j.str('id'),
        number: j.str('leaveNumber'),
        employeeName: j.str('employeeName'),
        employeeCode: j.str('employeeCode'),
        department: j.str('department'),
        leaveType: j.str('leaveType'),
        fromDate: j.str('fromDate'),
        toDate: j.str('toDate'),
        halfDay: j.boolean('halfDay'),
        days: j.number('days'),
        reason: j.str('reason'),
        status: j.str('status'),
        decisionNote: j.str('decisionNote'),
        decidedAt: j.date('decidedAt'),
        decidable: j.boolean('decidable'),
        createdAt: j.date('createdAt'),
      );
}

class PayslipRow {
  const PayslipRow({required this.id, required this.period, required this.netPay, required this.status});
  final String id;
  final String period;
  final String netPay;
  final String status;
  factory PayslipRow.fromJson(Json j) => PayslipRow(id: j.str('id'), period: j.str('period'), netPay: j.money('netPay'), status: j.str('status'));
}

class ClaimRow {
  const ClaimRow({required this.id, required this.number, required this.claimDate, required this.category, required this.amount, required this.description, required this.billReference, required this.hasAttachment, this.attachmentMime = '', required this.status, required this.decisionNote, required this.settlementMode, required this.settlementReference});
  final String id;
  final String number;
  final String claimDate;
  final String category;
  final String amount;
  final String description;
  final String billReference;
  final bool hasAttachment;
  final String attachmentMime;
  final String status;
  final String decisionNote;
  final String? settlementMode;
  final String settlementReference;

  factory ClaimRow.fromJson(Json j) => ClaimRow(
        id: j.str('id'),
        number: j.str('claimNumber'),
        claimDate: j.str('claimDate'),
        category: j.str('category'),
        amount: j.money('amount'),
        description: j.str('description'),
        billReference: j.str('billReference'),
        hasAttachment: j.objOrNull('attachment') != null,
        attachmentMime: j.obj('attachment').str('mimeType'),
        status: j.str('status'),
        decisionNote: j.str('decisionNote'),
        settlementMode: j.strOrNull('settlementMode'),
        settlementReference: j.str('settlementReference'),
      );
}

class LoanRow {
  const LoanRow({required this.id, required this.number, required this.loanType, required this.amount, required this.emiAmount, required this.repaidAmount, required this.outstanding, required this.instalmentsLeft, required this.status, required this.reason, required this.decisionNote, required this.issueDate, required this.repayments});
  final String id;
  final String number;
  final String loanType;
  final String amount;
  final String emiAmount;
  final String repaidAmount;
  final String outstanding;
  final int instalmentsLeft;
  final String status;
  final String reason;
  final String decisionNote;
  final String issueDate;
  final List<Json> repayments;

  factory LoanRow.fromJson(Json j) => LoanRow(
        id: j.str('id'),
        number: j.str('loanNumber'),
        loanType: j.str('loanType'),
        amount: j.money('amount'),
        emiAmount: j.money('emiAmount'),
        repaidAmount: j.money('repaidAmount'),
        outstanding: j.money('outstanding'),
        instalmentsLeft: j.integer('instalmentsLeft'),
        status: j.str('status'),
        reason: j.str('reason'),
        decisionNote: j.str('decisionNote'),
        issueDate: j.str('issueDate'),
        repayments: j.list('repayments'),
      );
}
