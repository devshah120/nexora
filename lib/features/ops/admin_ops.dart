
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../shared/forms/form_config.dart';
import 'op.dart';
import '../../core/theme/app_icons.dart';

/// Team members, roles, approval groups, financial years and activity.

const _roles = RefConfig('roles', url: '/api/admin/roles', detailField: 'description');

final usersOp = OpModule(
  key: 'users',
  title: 'Team Members',
  singular: 'Team Member',
  icon: AppIcons.manageAccounts,
  anyOf: const ['users.view'],
  list: '/api/admin/users',
  search: 'Search name, email or role',
  keywords: 'user login staff access password',
  row: (r) => OpRow(title: r.str('name'), subtitle: r.str('email'), meta: r.str('role'), status: r.str('status') == 'ACTIVE' ? '' : r.str('status')),
  sections: (r) => [
    OpSection('Login', rows: [
      ('Email', r.str('email')),
      ('Phone', r.str('phone')),
      ('Role', r.str('role')),
      ('Last signed in', r.date('lastLoginAt') == null ? 'Never' : Dates.dayTime(r.date('lastLoginAt'))),
      ('Added', Dates.day(r.date('createdAt'))),
    ]),
  ],
  create: OpAction(
    'Add member',
    anyOf: const ['users.create'],
    fullScreen: true,
    submitLabel: 'Add member',
    message: (_) => 'They sign in with this email and password. Hand the password over yourself; they can change it later.',
    form: (_) => oneSection(const [
      FieldConfig('name', 'Name', FieldType.text, required: true, minLength: 2),
      FieldConfig('email', 'Email', FieldType.email, required: true),
      FieldConfig('phone', 'Phone', FieldType.tel, required: true, minLength: 7),
      FieldConfig('roleId', 'Role', FieldType.reference, required: true, reference: _roles),
      FieldConfig('password', 'Temporary password', FieldType.text, required: true, minLength: 8, generatePassword: true),
    ]),
    run: (api, _, v) => api.post('/api/admin/users', body: v),
  ),
  actions: [
    OpAction(
      'Edit',
      primary: true,
      anyOf: const ['users.edit'],
      fullScreen: true,
      submitLabel: 'Save changes',
      initial: (r) => {'name': r['name'], 'phone': r['phone'], 'roleId': r['roleId']},
      form: (_) => oneSection(const [
        FieldConfig('name', 'Name', FieldType.text, required: true, minLength: 2),
        FieldConfig('phone', 'Phone', FieldType.tel, minLength: 7),
        FieldConfig('roleId', 'Role', FieldType.reference, required: true, reference: _roles, hint: 'A new role signs them out everywhere.'),
      ]),
      run: (api, r, v) => api.patch('/api/admin/users/${r.str('id')}', body: v),
    ),
    OpAction(
      'Disable login',
      anyOf: const ['users.disable'],
      danger: true,
      when: (r) => r.str('status') == 'ACTIVE',
      message: (_) => 'They are signed out everywhere and cannot sign in until enabled again. Their work stays.',
      run: (api, r, _) => api.patch('/api/admin/users/${r.str('id')}', body: {'status': 'DISABLED'}),
      done: 'Login disabled',
    ),
    OpAction(
      'Enable login',
      anyOf: const ['users.disable'],
      when: (r) => r.str('status') != 'ACTIVE',
      run: (api, r, _) => api.patch('/api/admin/users/${r.str('id')}', body: {'status': 'ACTIVE'}),
      done: 'Login enabled',
    ),
  ],
);

List<SectionConfig> _roleForm(Json _) => const [
      SectionConfig('Role', [
        FieldConfig('name', 'Name', FieldType.text, required: true, minLength: 2),
        FieldConfig('description', 'Description', FieldType.textarea, sendBlank: true),
      ]),
      SectionConfig('What they can do', [FieldConfig('permissions', 'Permissions', FieldType.permissions)]),
    ];

final rolesOp = OpModule(
  key: 'user-roles',
  title: 'Roles & Permissions',
  singular: 'Role',
  icon: AppIcons.admin,
  anyOf: const ['roles.view'],
  list: '/api/admin/roles',
  search: 'Search role',
  keywords: 'access rights permission rbac',
  row: (r) => OpRow(
    title: r.str('name'),
    subtitle: r.str('description'),
    meta: '${r.integer('members')} member(s) · ${r.boolean('fullAccess') ? 'full access' : '${r.strings('permissions').length} permissions'}',
    status: r.boolean('isActive', true) ? '' : 'INACTIVE',
  ),
  sections: (r) {
    final held = r.strings('permissions').toSet();
    return [
      OpSection('Role', rows: [('Kind', r.boolean('isSystemRole') ? 'Built in, cannot be changed' : 'Your own'), ('Access', r.boolean('fullAccess') ? 'Everything' : '')]),
      if (!r.boolean('fullAccess'))
        for (final g in FormCatalog.current.permissionGroups)
          OpSection(g.label, rows: [
            for (final m in g.modules)
              if (m.keys.any(held.contains)) (m.label, [for (final a in m.actions) if (held.contains('${m.key}.$a')) humanize(a)].join(', ')),
          ]),
    ];
  },
  create: OpAction('New role', anyOf: const ['roles.manage'], fullScreen: true, submitLabel: 'Create role', form: _roleForm, run: (api, _, v) => api.post('/api/admin/roles', body: v)),
  actions: [
    OpAction(
      'Edit',
      primary: true,
      anyOf: const ['roles.manage'],
      when: (r) => !r.boolean('isSystemRole'),
      fullScreen: true,
      submitLabel: 'Save changes',
      initial: (r) => {'name': r['name'], 'description': r['description'], 'permissions': r['permissions']},
      form: _roleForm,
      run: (api, r, v) => api.patch('/api/admin/roles/${r.str('id')}', body: v),
    ),
    OpAction(
      'Copy',
      anyOf: const ['roles.manage'],
      when: (r) => !r.boolean('fullAccess'),
      fullScreen: true,
      submitLabel: 'Create role',
      initial: (r) => {'name': '${r.str('name')} copy', 'description': r['description'], 'permissions': r['permissions']},
      form: _roleForm,
      run: (api, _, v) => api.post('/api/admin/roles', body: v),
    ),
    OpAction(
      'Deactivate',
      anyOf: const ['roles.manage'],
      when: (r) => !r.boolean('isSystemRole') && r.boolean('isActive', true),
      message: (_) => 'It can no longer be given to anyone.',
      run: (api, r, _) => api.patch('/api/admin/roles/${r.str('id')}', body: {'isActive': false}),
    ),
    OpAction('Activate', anyOf: const ['roles.manage'], when: (r) => !r.boolean('isSystemRole') && !r.boolean('isActive', true), run: (api, r, _) => api.patch('/api/admin/roles/${r.str('id')}', body: {'isActive': true})),
    OpAction(
      'Delete role',
      anyOf: const ['roles.manage'],
      danger: true,
      closes: true,
      when: (r) => !r.boolean('isSystemRole'),
      message: (_) => 'Only a role nobody has can be deleted.',
      run: (api, r, _) => api.delete('/api/admin/roles/${r.str('id')}'),
    ),
  ],
);

List<SectionConfig> _groupForm(Json _) => oneSection([
      const FieldConfig('name', 'Name', FieldType.text, required: true),
      const FieldConfig('description', 'Description', FieldType.text, sendBlank: true),
      const FieldConfig('userIds', 'Members', FieldType.multiReference, required: true, reference: RefConfig('users', url: '/api/approvals/users', detailField: 'email')),
      FieldConfig('status', 'Status', FieldType.select, required: true, defaultValue: 'ACTIVE', options: optionsOf(const ['ACTIVE', 'INACTIVE'])),
    ]);

final approvalGroupsOp = OpModule(
  key: 'approval-groups',
  title: 'Approval User Groups',
  singular: 'User Group',
  icon: AppIcons.team,
  anyOf: const ['approval-groups.view', 'approvals.view'],
  list: '/api/approvals/groups',
  search: 'Search group or member',
  keywords: 'approvers team',
  row: (r) => OpRow(title: r.str('name'), subtitle: [for (final u in r.list('users')) u.str('name')].join(', '), meta: r.str('description'), status: r.str('status') == 'ACTIVE' ? '' : r.str('status')),
  sections: (r) => [OpSection('Members', lines: [for (final u in r.list('users')) OpLine(u.str('name'))])],
  create: OpAction('New group', anyOf: const ['approval-groups.manage'], fullScreen: true, submitLabel: 'Create group', form: _groupForm, run: (api, _, v) => api.post('/api/approvals/groups', body: v)),
  actions: [
    OpAction(
      'Edit',
      primary: true,
      anyOf: const ['approval-groups.manage'],
      fullScreen: true,
      submitLabel: 'Save changes',
      initial: (r) => {'name': r['name'], 'description': r['description'], 'status': r['status'], 'userIds': [for (final u in r.list('users')) u.str('id')]},
      form: _groupForm,
      run: (api, r, v) => api.put('/api/approvals/groups/${r.str('id')}', body: v),
    ),
    OpAction(
      'Delete group',
      anyOf: const ['approval-groups.manage'],
      danger: true,
      closes: true,
      message: (_) => 'A group still named in an approval scheme cannot be deleted.',
      run: (api, r, _) => api.delete('/api/approvals/groups/${r.str('id')}'),
    ),
  ],
);

OpAction _yearAction(String label, String action, String message, bool Function(Json) when, {bool danger = false, bool primary = false}) => OpAction(
      label,
      anyOf: const ['financial-years.manage'],
      danger: danger,
      primary: primary,
      when: when,
      message: (_) => message,
      run: (api, r, _) => api.patch('/api/financial-years/${r.str('id')}', body: {'action': action}),
    );

final financialYearsOp = OpModule(
  key: 'financial-years',
  title: 'Financial Years',
  singular: 'Financial Year',
  icon: AppIcons.dateRange,
  anyOf: const ['financial-years.manage', 'financial-years.view', 'settings.view'],
  list: '/api/financial-years',
  keywords: 'year close reopen accounting period',
  row: (r) => OpRow(title: r.str('label'), subtitle: '${Dates.day(r.date('startDate'))} – ${Dates.day(r.date('endDate'))}', meta: r.boolean('isCurrent') ? 'Current year' : '', status: r.str('status')),
  sections: (r) => [OpSection('Year', rows: [('Current', r.boolean('isCurrent') ? 'Yes' : 'No'), ('Closed', r.date('closedAt') == null ? '' : Dates.day(r.date('closedAt')))])],
  create: OpAction(
    'Open next year',
    anyOf: const ['financial-years.manage'],
    message: (_) => 'Adds the year after the latest one. It becomes current only when you choose so.',
    run: (api, _, _) => api.post('/api/financial-years'),
  ),
  actions: [
    _yearAction('Make current', 'set-current', 'New documents are numbered and posted in this year.', (r) => !r.boolean('isCurrent') && r.str('status') == 'OPEN', primary: true),
    _yearAction('Close year', 'close', 'Nothing more can be posted in this year until it is reopened.', (r) => r.str('status') == 'OPEN', danger: true),
    _yearAction('Reopen year', 'reopen', 'Posting in this year is allowed again.', (r) => r.str('status') != 'OPEN'),
  ],
);

final activityOp = OpModule(
  key: 'logs',
  title: 'Activity Log',
  singular: 'Activity',
  icon: AppIcons.history,
  anyOf: const ['audit-logs.view'],
  list: '/api/admin/audit-logs',
  paged: true,
  filters: [for (final a in const ['', 'CREATE', 'UPDATE', 'DELETE', 'APPROVE', 'CANCEL']) OpFilter(a.isEmpty ? 'All' : humanize(a), a.isEmpty ? const {} : {'action': a})],
  keywords: 'audit trail who changed',
  row: (r) => OpRow(title: '${humanize(r.str('action'))} · ${humanize(r.str('documentType', r.str('module')))}', subtitle: r.str('user'), meta: [Dates.dayTime(r.date('at')), r.str('reason')].where((s) => s.isNotEmpty).join(' · ')),
  sections: (r) => [OpSection('Details', rows: [('Area', humanize(r.str('module').replaceAll('.', ' '))), ('Reason', r.str('reason')), ('IP address', r.str('ip'))])],
);
