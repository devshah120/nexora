
import '../../core/utils/json.dart';
import '../../shared/forms/form_config.dart';
import '../hr/data/hr_repository.dart';
import 'hr_ops.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// Attendance corrections as an employee asks for them and as their manager
/// decides them. HR's own side is `correctionsOp`.

const _path = '/api/hr/self/attendance-requests';
const _timed = ['PRESENT', 'HALF_DAY', 'ON_DUTY'];

/// [OpAction.initial] takes the day tapped on the calendar.
final askCorrection = OpAction(
  'Ask for a correction',
  anyOf: const [SelfPerms.attendance],
  fullScreen: true,
  submitLabel: 'Send request',
  message: (_) => 'It goes to your manager or HR. Your attendance changes once they approve.',
  initial: (r) => {'date': r['date'], 'status': 'PRESENT', 'checkIn': r['checkIn'], 'checkOut': r['checkOut']},
  form: (_) => oneSection([
    const FieldConfig('date', 'Day', FieldType.date, required: true),
    FieldConfig('status', 'It should say', FieldType.select, required: true, options: optionsOf(const ['PRESENT', 'HALF_DAY', 'ON_DUTY'])),
    const FieldConfig('checkIn', 'In time', FieldType.time, showWhenField: 'status', showWhenValues: _timed),
    const FieldConfig('checkOut', 'Out time', FieldType.time, showWhenField: 'status', showWhenValues: _timed),
    const FieldConfig('reasonId', 'Reason', FieldType.reference, reference: RefConfig('reasons', url: '$_path/options#reasons')),
    const FieldConfig('reason', 'Remarks', FieldType.textarea, hint: 'Needed when no reason is chosen'),
  ]),
  run: (api, _, v) => api.post(_path, body: v),
  done: 'Correction request sent',
);

final myCorrectionsOp = OpModule(
  key: 'my-corrections',
  title: 'My Corrections',
  singular: 'Correction',
  icon: AppIcons.calendarEdit,
  anyOf: const [SelfPerms.attendance],
  list: _path,
  paged: true,
  filters: OpFilter.statuses(const ['PENDING', 'APPROVED', 'REJECTED', 'CANCELLED']),
  row: (r) => correctionRow({...r, 'employeeName': null}),
  sections: correctionSections,
  create: askCorrection,
  actions: [
    OpAction(
      'Withdraw request',
      danger: true,
      closes: true,
      when: (r) => r.str('status') == 'PENDING',
      run: (api, r, _) => api.delete('$_path/${r.str('id')}'),
      done: 'Request withdrawn',
    ),
  ],
);

final teamCorrectionsOp = OpModule(
  key: 'team-corrections',
  title: 'Team Corrections',
  singular: 'Correction',
  icon: AppIcons.calendarEdit,
  anyOf: const [SelfPerms.team],
  list: '/api/hr/self/team/attendance-requests',
  paged: true,
  filters: OpFilter.statuses(const ['PENDING', 'APPROVED', 'REJECTED'], all: false),
  row: correctionRow,
  sections: correctionSections,
  actions: decisions(anyOf: const [SelfPerms.team], path: '/api/hr/self/team/attendance-requests', when: (r) => r.str('status') == 'PENDING' && r.boolean('decidable', true)),
);
