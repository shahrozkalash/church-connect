part of '../main.dart';

// ---------------------------------------------------------------------------
// Visitors, departments, pastoral, reports, activity, settings, lock screen
// ---------------------------------------------------------------------------

PinManager appPinManager() =>
    PinManager(const FlutterSecureStore(), kAppPinKey);
PinManager pastoralPinManager() =>
    PinManager(const FlutterSecureStore(), kPastoralPinKey);

String? _pinRule(String t) =>
    RegExp(r'^\d{4,6}$').hasMatch(t) ? null : 'PIN must be 4 to 6 digits';
String? _pastoralPinRule(String t) => RegExp(r'^\d{6}$').hasMatch(t)
    ? null
    : 'Pastoral PIN must be exactly 6 digits';

List<TextInputFormatter> _pinFormatters(int max) => [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(max)
    ];

Future<void> openPastoral(BuildContext context) async {
  final manager = pastoralPinManager();
  if (!await manager.isSet()) {
    if (!context.mounted) return;
    final v = await askFields(
      context,
      'Set pastoral PIN',
      [
        FieldSpec('Create a 6-digit pastoral PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pastoralPinRule),
        FieldSpec('Repeat pastoral PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pastoralPinRule),
      ],
      saveLabel: 'Save pastoral PIN',
      intro:
          'This PIN protects only the confidential pastoral notes. It is separate from the app lock PIN.',
    );
    if (v == null || !context.mounted) return;
    if (v[0] != v[1]) {
      showSnack(context, 'The two PINs did not match. Nothing was saved.');
      return;
    }
    await manager.setPin(v[0]);
    if (!context.mounted) return;
    Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => const PastoralPage()));
    return;
  }
  if (!context.mounted) return;
  final entered = await askFields(
    context,
    'Pastoral records locked',
    [
      FieldSpec('Enter pastoral PIN',
          required: true,
          type: TextInputType.number,
          obscure: true,
          formatters: _pinFormatters(6))
    ],
    saveLabel: 'Unlock pastoral records',
    intro: 'This is the pastoral PIN — not the app lock PIN.',
  );
  if (entered == null || !context.mounted) return;
  final result =
      await withBusy(context, 'Checking PIN…', () => manager.check(entered[0]));
  if (!context.mounted) return;
  switch (result.status) {
    case PinCheck.ok:
      Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => const PastoralPage()));
    case PinCheck.lockedOut:
      showSnack(context,
          'Too many incorrect attempts. Try again in ${result.wait.inSeconds} seconds.');
    case PinCheck.wrong:
      showSnack(context, 'Incorrect pastoral PIN.');
    case PinCheck.notSet:
      showSnack(context, 'No pastoral PIN is set yet.');
  }
}

// ---------------------------------------------------------------------------
// Visitors
// ---------------------------------------------------------------------------

class VisitorsPage extends StatelessWidget {
  const VisitorsPage({super.key});

  Future<void> add(BuildContext context) async {
    final v = await askFields(
        context,
        'Register visitor',
        [
          FieldSpec('Full name', required: true),
          FieldSpec('Phone', type: TextInputType.phone),
          FieldSpec('Visit date',
              required: true, isDate: true, initial: today()),
          FieldSpec('Invited by'),
          FieldSpec('Follow-up notes', lines: 2),
          FieldSpec('Other notes', lines: 2),
        ],
        saveLabel: 'Register visitor');
    if (v == null) return;
    final id = await DB.instance.insert('visitors', {
      'full_name': v[0],
      'phone': textOrNull(v[1]),
      'visit_date': v[2],
      'invited_by': textOrNull(v[3]),
      'follow_up': textOrNull(v[4]),
      'notes': textOrNull(v[5]),
    });
    await DB.instance.audit('Created', 'Visitor', recordId: id, details: v[0]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Visitor register')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add visitor'),
        ),
        body: DbBuilder<List<Map<String, Object?>>>(
          load: () => DB.instance
              .rows('SELECT * FROM visitors ORDER BY visit_date DESC, id DESC'),
          builder: (c, l) {
            if (l.isEmpty) {
              return EmptyState(
                  'No visitors yet',
                  'Register first-time visitors and keep follow-up notes.',
                  Icons.person_search,
                  actionLabel: 'Add visitor',
                  onAction: () => add(context));
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                children: [
                  Text(
                      '${l.length} ${l.length == 1 ? 'visitor' : 'visitors'} registered',
                      style: Theme.of(c).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  ...l.map((r) {
                    final lines = <String>[
                      'Visited ${dateLabel(r['visit_date']?.toString())}',
                      if (hasText(r['phone'])) r['phone'].toString(),
                      if (hasText(r['invited_by']))
                        'Invited by ${r['invited_by']}',
                      if (hasText(r['follow_up']))
                        'Follow-up: ${r['follow_up']}',
                      if (hasText(r['notes'])) r['notes'].toString(),
                    ];
                    return Card(
                      child: ListTile(
                        isThreeLine: lines.length > 2,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading: const IconSquare(Icons.person_outline),
                        title: Text(r['full_name'].toString(),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(lines.join('\n')),
                        trailing: IconButton(
                          icon:
                              const Icon(Icons.delete_outline, color: CC.muted),
                          onPressed: () => confirmDelete(
                              c,
                              () => DB.instance.deleteWithAudit(
                                  'visitors', r['id'] as int, 'Visitor')),
                        ),
                      ),
                    );
                  }),
                ]);
          },
        ),
      );
}

// ---------------------------------------------------------------------------
// Departments
// ---------------------------------------------------------------------------

class DepartmentsPage extends StatelessWidget {
  const DepartmentsPage({super.key});

  Future<void> add(BuildContext context) async {
    final v = await askFields(
        context,
        'Create department',
        [
          FieldSpec('Department name', required: true),
          FieldSpec('Leader'),
          FieldSpec('Description', lines: 3),
        ],
        saveLabel: 'Create department');
    if (v == null) return;
    final id = await DB.instance.insert('departments', {
      'name': v[0],
      'leader': textOrNull(v[1]),
      'description': textOrNull(v[2])
    });
    await DB.instance
        .audit('Created', 'Department', recordId: id, details: v[0]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Departments & ministries')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add department'),
        ),
        body: DbBuilder<List<Map<String, Object?>>>(
          load: () => DB.instance.rows(
              'SELECT d.*, COUNT(dm.id) AS member_count FROM departments d '
              'LEFT JOIN department_members dm ON dm.department_id=d.id GROUP BY d.id ORDER BY d.name COLLATE NOCASE'),
          builder: (c, l) {
            if (l.isEmpty) {
              return EmptyState(
                  'No departments yet',
                  'Create ministry teams, then assign members to them.',
                  Icons.groups_2_outlined,
                  actionLabel: 'Add department',
                  onAction: () => add(context));
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                children: [
                  Text(
                      '${l.length} ${l.length == 1 ? 'department' : 'departments'} • tap one to assign members',
                      style: Theme.of(c).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  ...l.map((r) {
                    final count = r['member_count'] as int? ?? 0;
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading: const IconSquare(Icons.groups_2_outlined),
                        title: Text(r['name'].toString(),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          if (hasText(r['leader'])) 'Led by ${r['leader']}',
                          if (hasText(r['description']))
                            r['description'].toString(),
                        ].join('\n')),
                        onTap: () => Navigator.push(
                            c,
                            MaterialPageRoute<void>(
                                builder: (_) => DepartmentPage(department: r))),
                        trailing:
                            Row(mainAxisSize: MainAxisSize.min, children: [
                          StatusPill(
                              '$count ${count == 1 ? 'member' : 'members'}'),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: CC.muted),
                            onPressed: () => confirmDelete(
                              context,
                              () =>
                                  DB.instance.deleteDepartment(r['id'] as int),
                              title: 'Delete department?',
                              message:
                                  'Members are kept; only their assignment to this department is removed.',
                            ),
                          ),
                        ]),
                      ),
                    );
                  }),
                ]);
          },
        ),
      );
}

class DepartmentPage extends StatelessWidget {
  final Map<String, Object?> department;
  const DepartmentPage({super.key, required this.department});

  @override
  Widget build(BuildContext context) {
    final deptId = department['id'] as int;
    return Scaffold(
      appBar: AppBar(title: Text(department['name'].toString())),
      body: DbBuilder<List<Map<String, Object?>>>(
        load: () => DB.instance.rows(
            'SELECT m.id, m.first_name, m.last_name, m.status, '
            'CASE WHEN dm.id IS NULL THEN 0 ELSE 1 END AS assigned '
            'FROM members m LEFT JOIN department_members dm ON dm.member_id=m.id AND dm.department_id=? '
            'ORDER BY m.last_name COLLATE NOCASE, m.first_name COLLATE NOCASE',
            [deptId]),
        builder: (c, l) {
          if (l.isEmpty) {
            return const EmptyState(
                'No members yet',
                'Add members first, then assign them to this department.',
                Icons.people_outline);
          }
          final assignedCount = l.where((m) => m['assigned'] == 1).length;
          return ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                if (hasText(department['description']))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(department['description'].toString(),
                        style: Theme.of(c).textTheme.bodySmall),
                  ),
                SectionHeading('Who serves here',
                    trailing: '$assignedCount assigned'),
                ...l.map((m) {
                  final assigned = m['assigned'] == 1;
                  final inactive = (m['status'] ?? 'Active') != 'Active';
                  return Card(
                    child: CheckboxListTile(
                      value: assigned,
                      activeColor: CC.navy,
                      secondary: InitialsAvatar(
                          initialsOf(m['first_name'].toString(),
                              m['last_name'].toString()),
                          radius: 19),
                      title: Text('${m['first_name']} ${m['last_name']}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: inactive ? Text(m['status'].toString()) : null,
                      onChanged: (v) => DB.instance.setDepartmentMember(
                          deptId, m['id'] as int, v ?? false),
                    ),
                  );
                }),
              ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pastoral records
// ---------------------------------------------------------------------------

class PastoralPage extends StatelessWidget {
  const PastoralPage({super.key});

  Future<void> add(BuildContext context) async {
    final v = await askFields(
        context,
        'Confidential pastoral note',
        [
          FieldSpec('Person name', required: true),
          FieldSpec('Category (e.g. Visit, Counselling)'),
          FieldSpec('Details', required: true, lines: 4),
          FieldSpec('Follow-up date', isDate: true),
        ],
        saveLabel: 'Save note',
        intro:
            'Confidential. Only people who know the pastoral PIN can open these notes.');
    if (v == null) return;
    final id = await DB.instance.insert('pastoral_records', {
      'person_name': v[0],
      'category': v[1].isEmpty ? 'General' : v[1],
      'details': v[2],
      'record_date': today(),
      'follow_up_date': textOrNull(v[3]),
      'status': 'Open',
    });
    await DB.instance.audit('Created', 'Pastoral record',
        recordId: id, details: 'Confidential record');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pastoral records')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add note'),
        ),
        body: DbBuilder<List<Map<String, Object?>>>(
          load: () => DB.instance.rows(
              'SELECT * FROM pastoral_records ORDER BY record_date DESC, id DESC'),
          builder: (c, l) {
            if (l.isEmpty) {
              return EmptyState(
                  'No pastoral notes',
                  'Confidential notes and follow-up dates will appear here.',
                  Icons.lock_outline,
                  actionLabel: 'Add note',
                  onAction: () => add(context));
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                children: [
                  const Card(
                    color: CC.navy,
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(Icons.lock_outline, color: CC.gold),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                              'Confidential — handle with care and close this screen when finished.',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                  ),
                  ...l.map((r) {
                    final open = (r['status'] ?? 'Open') == 'Open';
                    final id = r['id'] as int;
                    return Card(
                      child: ListTile(
                        isThreeLine: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading: IconSquare(open
                            ? Icons.lock_open_outlined
                            : Icons.check_circle_outline),
                        title: Row(children: [
                          Expanded(
                            child: Text(r['person_name'].toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                          ),
                          StatusPill(open ? 'Open' : 'Closed',
                              background:
                                  open ? CC.goldTint : const Color(0xFFE2F1E7),
                              foreground: open ? CC.navy : CC.success),
                        ]),
                        subtitle: Text([
                          '${r['category']} • ${dateLabel(r['record_date']?.toString())}',
                          r['details'].toString(),
                          if (hasText(r['follow_up_date']))
                            'Follow up: ${dateLabel(r['follow_up_date']?.toString())}',
                        ].join('\n')),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'toggle') {
                              DB.instance.update('pastoral_records',
                                  {'status': open ? 'Closed' : 'Open'}, id);
                            } else {
                              confirmDelete(
                                  c,
                                  () => DB.instance.deleteWithAudit(
                                      'pastoral_records',
                                      id,
                                      'Pastoral record'));
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem<String>(
                                value: 'toggle',
                                child: Text(open ? 'Mark closed' : 'Reopen')),
                            const PopupMenuItem<String>(
                                value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  }),
                ]);
          },
        ),
      );
}

// ---------------------------------------------------------------------------
// Reports + activity
// ---------------------------------------------------------------------------

class ReportsData {
  final int members, active, families, visitors, attendance;
  final List<Map<String, Object?>> giving, birthdays, anniversaries;
  const ReportsData(this.members, this.active, this.families, this.visitors,
      this.attendance, this.giving, this.birthdays, this.anniversaries);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  Future<ReportsData> load() async {
    final db = DB.instance;
    return ReportsData(
      await db.count('SELECT COUNT(*) FROM members'),
      await db.count("SELECT COUNT(*) FROM members WHERE status='Active'"),
      await db.count('SELECT COUNT(*) FROM families'),
      await db.count('SELECT COUNT(*) FROM visitors'),
      await db.count('SELECT COUNT(*) FROM attendance WHERE present=1'),
      await db.rows(
          'SELECT currency,SUM(amount) AS total,COUNT(*) AS n FROM donations GROUP BY currency ORDER BY currency'),
      upcomingByDate(
          await db.rows(
              "SELECT first_name,last_name,birth_date FROM members WHERE birth_date IS NOT NULL AND birth_date!=''"),
          'birth_date'),
      upcomingByDate(
          await db.rows(
              "SELECT first_name,last_name,joined_date FROM members WHERE joined_date IS NOT NULL AND joined_date!=''"),
          'joined_date'),
    );
  }

  Widget _dateList(BuildContext context, String title,
          List<Map<String, Object?>> rows, String key, IconData icon) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeading(title),
        if (rows.isEmpty)
          const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child:
                    Text('None recorded.', style: TextStyle(color: CC.muted))),
          ),
        ...rows.take(15).map((r) => Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                leading: IconSquare(icon, size: 38),
                title: Text('${r['first_name']} ${r['last_name']}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${dateLabel(r[key]?.toString())} • ${daysLabel(r['_days'])}'),
              ),
            )),
        const SizedBox(height: 10),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: DbBuilder<ReportsData>(
          load: load,
          builder: (c, d) => ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
              children: [
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.55,
                  children: [
                    StatTile(
                        label: 'Members (${d.active} active)',
                        value: '${d.members}',
                        icon: Icons.people_alt_outlined),
                    StatTile(
                        label: 'Families',
                        value: '${d.families}',
                        icon: Icons.family_restroom),
                    StatTile(
                        label: 'Visitors',
                        value: '${d.visitors}',
                        icon: Icons.person_search),
                    StatTile(
                        label: 'Attendance marks (present)',
                        value: '${d.attendance}',
                        icon: Icons.fact_check_outlined),
                  ],
                ),
                const SizedBox(height: 16),
                const SectionHeading('Giving by currency'),
                if (d.giving.isEmpty)
                  const Card(
                    child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No giving recorded.',
                            style: TextStyle(color: CC.muted))),
                  ),
                ...d.giving.map((r) => Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading:
                            const IconSquare(Icons.volunteer_activism_outlined),
                        title: Text(
                            money(
                                r['total'], r['currency']?.toString() ?? 'PKR'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 17)),
                        subtitle: Text(
                            '${r['n']} ${r['n'] == 1 ? 'record' : 'records'}'),
                      ),
                    )),
                const SizedBox(height: 10),
                _dateList(c, 'Birthdays (soonest first)', d.birthdays,
                    'birth_date', Icons.cake_outlined),
                _dateList(c, 'Membership anniversaries', d.anniversaries,
                    'joined_date', Icons.celebration_outlined),
              ]),
        ),
      );
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Activity log')),
        body: DbBuilder<List<Map<String, Object?>>>(
          load: () => DB.instance
              .rows('SELECT * FROM audit_log ORDER BY id DESC LIMIT 100'),
          builder: (c, logs) {
            if (logs.isEmpty) {
              return const EmptyState(
                  'No activity yet',
                  'Creations, deletions, exports and restores will be logged here.',
                  Icons.history);
            }
            String when(Object? v) {
              final d = DateTime.tryParse(v?.toString() ?? '');
              return d == null
                  ? (v?.toString() ?? '')
                  : DateFormat('d MMM yyyy, HH:mm').format(d);
            }

            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
                children: [
                  Text('Latest ${logs.length} entries',
                      style: Theme.of(c).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  ...logs.map((r) => Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          leading: const IconSquare(Icons.history, size: 38),
                          title: Text('${r['action']} ${r['record_type']}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text([
                            if (hasText(r['details'])) r['details'].toString(),
                            when(r['created_at']),
                          ].join('\n')),
                        ),
                      )),
                ]);
          },
        ),
      );
}

// ---------------------------------------------------------------------------
// Settings: app lock, pastoral PIN, backup & restore, export
// ---------------------------------------------------------------------------

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool? appPinSet;
  bool? pastoralPinSet;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final a = await appPinManager().isSet();
    final p = await pastoralPinManager().isSet();
    if (mounted) {
      setState(() {
        appPinSet = a;
        pastoralPinSet = p;
      });
    }
  }

  // -- app lock -------------------------------------------------------------

  Future<void> _enableAppLock() async {
    final v = await askFields(
      context,
      'Set app lock PIN',
      [
        FieldSpec('Create a 4–6 digit PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pinRule),
        FieldSpec('Repeat PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pinRule),
      ],
      saveLabel: 'Turn on app lock',
      intro:
          'The app will ask for this PIN when it opens and after a minute in the background.\n\n'
          'Important: if you forget this PIN there is no reset. You would have to clear the app data and restore '
          'your portable password backup — so make a backup first and keep its password safe.',
    );
    if (v == null || !mounted) return;
    if (v[0] != v[1]) {
      showSnack(
          context, 'The two PINs did not match. App lock was not turned on.');
      return;
    }
    await withBusy(context, 'Saving PIN…', () => appPinManager().setPin(v[0]));
    await refresh();
    if (mounted)
      showSnack(
          context, 'App lock is on. The PIN will be asked when the app opens.');
  }

  Future<bool> _verifyCurrentAppPin(String actionLabel) async {
    final v = await askFields(
      context,
      'Enter current app PIN',
      [
        FieldSpec('Current app PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6))
      ],
      saveLabel: actionLabel,
    );
    if (v == null || !mounted) return false;
    final result = await withBusy(
        context, 'Checking PIN…', () => appPinManager().check(v[0]));
    if (!mounted) return false;
    if (result.status == PinCheck.ok) return true;
    showSnack(
        context,
        result.status == PinCheck.lockedOut
            ? 'Too many incorrect attempts. Try again in ${result.wait.inSeconds} seconds.'
            : 'Incorrect app PIN.');
    return false;
  }

  Future<void> _changeAppLock() async {
    if (!await _verifyCurrentAppPin('Continue')) return;
    if (!mounted) return;
    final v = await askFields(
      context,
      'Change app lock PIN',
      [
        FieldSpec('New 4–6 digit PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pinRule),
        FieldSpec('Repeat new PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pinRule),
      ],
      saveLabel: 'Save new PIN',
    );
    if (v == null || !mounted) return;
    if (v[0] != v[1]) {
      showSnack(context, 'The two PINs did not match. Nothing was changed.');
      return;
    }
    await withBusy(context, 'Saving PIN…', () => appPinManager().setPin(v[0]));
    if (mounted) showSnack(context, 'App lock PIN changed.');
  }

  Future<void> _disableAppLock() async {
    if (!await _verifyCurrentAppPin('Turn off app lock')) return;
    await appPinManager().clearPin();
    await refresh();
    if (mounted) showSnack(context, 'App lock is off.');
  }

  // -- pastoral PIN -----------------------------------------------------------

  Future<void> _pastoralPinAction() async {
    final manager = pastoralPinManager();
    if (!await manager.isSet()) {
      if (!mounted) return;
      await openPastoral(context);
      await refresh();
      return;
    }
    if (!mounted) return;
    final v = await askFields(
      context,
      'Change pastoral PIN',
      [
        FieldSpec('Current pastoral PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6)),
        FieldSpec('New 6-digit pastoral PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pastoralPinRule),
        FieldSpec('Repeat new pastoral PIN',
            required: true,
            type: TextInputType.number,
            obscure: true,
            formatters: _pinFormatters(6),
            validator: _pastoralPinRule),
      ],
      saveLabel: 'Save new pastoral PIN',
      intro:
          'This changes only the pastoral-notes PIN. The app lock PIN stays the same.',
    );
    if (v == null || !mounted) return;
    if (v[1] != v[2]) {
      showSnack(
          context, 'The two new PINs did not match. Nothing was changed.');
      return;
    }
    final result =
        await withBusy(context, 'Checking PIN…', () => manager.check(v[0]));
    if (!mounted) return;
    if (result.status != PinCheck.ok) {
      showSnack(
          context,
          result.status == PinCheck.lockedOut
              ? 'Too many incorrect attempts. Try again in ${result.wait.inSeconds} seconds.'
              : 'Current pastoral PIN is incorrect. Nothing was changed.');
      return;
    }
    await withBusy(context, 'Saving PIN…', () => manager.setPin(v[1]));
    if (mounted) showSnack(context, 'Pastoral PIN changed.');
  }

  // -- portable backup --------------------------------------------------------

  Future<void> _exportPortableBackup() async {
    final v = await askFields(
      context,
      'Create portable backup',
      [
        FieldSpec('Backup password (at least 8 characters)',
            required: true,
            obscure: true,
            helper:
                'Anyone with this file and password can open the records. Keep both safe.',
            validator: (t) =>
                t.length < 8 ? 'Use at least 8 characters' : null),
        FieldSpec('Repeat backup password', required: true, obscure: true),
      ],
      saveLabel: 'Create backup file',
      intro:
          'This backup restores on any phone with Church Connect — you only need its password.\n\n'
          'If you forget the password, the backup cannot be opened. There is no recovery. '
          'Write the password down and keep it somewhere safe, separate from the file.',
    );
    if (v == null || !mounted) return;
    if (v[0] != v[1]) {
      showSnack(
          context, 'The two passwords did not match. No backup was created.');
      return;
    }
    try {
      final file = await withBusy(
          context, 'Encrypting backup… this takes a few seconds.', () async {
        final tables = await DB.instance.exportTables();
        final bytes =
            await PortableBackup.encrypt(tables: tables, password: v[0]);
        final dir = await getTemporaryDirectory();
        final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
        final f =
            File(p.join(dir.path, 'church_connect_backup_$stamp.ccbackup'));
        await f.writeAsBytes(bytes, flush: true);
        return f;
      });
      final result = await ExternalFlow.run(() => Share.shareXFiles(
          [XFile(file.path)],
          text:
              'Church Connect portable backup. It opens only with its backup password. Keep both safe.'));
      if (result.status == ShareResultStatus.success) {
        await DB.instance.audit('Backup', 'Portable backup');
        if (mounted)
          showSnack(context,
              'Portable backup created. Keep the file and its password safe.');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Backup failed: $e');
    }
  }

  Future<void> _restoreBackup() async {
    final picked = await ExternalFlow.run(() =>
        FilePicker.platform.pickFiles(type: FileType.any, withData: false));
    final path = (picked == null || picked.files.isEmpty)
        ? null
        : picked.files.first.path;
    if (path == null || !mounted) return;
    final file = File(path);
    List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (e) {
      if (mounted) showSnack(context, 'That file could not be read.');
      return;
    }
    if (!mounted) return;
    if (PortableBackup.looksLikePortableBackup(bytes)) {
      await _restorePortable(bytes);
    } else {
      await _restoreLegacy(file);
    }
  }

  Future<void> _restorePortable(List<int> bytes) async {
    final v = await askFields(
      context,
      'Open portable backup',
      [FieldSpec('Backup password', required: true, obscure: true)],
      saveLabel: 'Open backup',
      intro: 'Enter the password that was set when this backup was created.',
    );
    if (v == null || !mounted) return;
    DecodedBackup backup;
    try {
      backup = await withBusy(
          context,
          'Opening backup… this takes a few seconds.',
          () => PortableBackup.decrypt(bytes, v[0]));
    } on BackupException catch (e) {
      if (mounted) showSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    final counts = backup.counts;
    final when = backup.createdAt == null
        ? 'an unknown date'
        : DateFormat('d MMM yyyy, HH:mm').format(backup.createdAt!);
    final yes = await confirmAction(
      context,
      title: 'Replace all records?',
      message:
          'This backup was created on $when by Church Connect ${backup.appVersion}.\n\n'
          'It contains ${counts['members']} members, ${counts['families']} families, '
          '${counts['attendance']} attendance marks, ${counts['donations']} giving records, '
          '${counts['events']} events, ${counts['visitors']} visitors, '
          '${counts['departments']} departments and ${counts['pastoral_records']} pastoral notes.\n\n'
          'Restoring replaces everything currently on this phone. Make a backup of the current records first if you need them.',
      confirmLabel: 'Replace records',
      destructive: true,
    );
    if (!yes || !mounted) return;
    try {
      await withBusy(context, 'Restoring records…',
          () => DB.instance.applyPortableRestore(backup));
      if (mounted)
        showSnack(context,
            'Backup restored. All records now come from the backup file.');
    } catch (e) {
      if (mounted)
        showSnack(
            context, 'Restore failed — your existing records were kept. ($e)');
    }
  }

  Future<void> _restoreLegacy(File file) async {
    final yes = await confirmAction(
      context,
      title: 'Restore old-style backup?',
      message:
          'This looks like an old (.db) backup. Old backups only open on the same phone and installation '
          'that created them — they cannot move records to a new phone.\n\n'
          'Restoring replaces all current records. If the file cannot be opened, your current records are kept.',
      confirmLabel: 'Replace records',
      destructive: true,
    );
    if (!yes || !mounted) return;
    try {
      await DB.instance.restoreFrom(file);
      if (mounted) showSnack(context, 'Old backup restored.');
    } catch (e) {
      if (mounted) {
        showSnack(context,
            'Restore failed — your existing records were kept. Old backups only open on the phone that made them.');
      }
    }
  }

  Future<void> _exportLegacyBackup() async {
    try {
      await DB.instance.checkpoint();
      final source = File(await DB.instance.dbPath());
      if (!await source.exists()) {
        if (mounted) showSnack(context, 'No database file was found.');
        return;
      }
      final temp = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final copy = await source
          .copy(p.join(temp.path, 'church_connect_old_backup_$stamp.db'));
      final result = await ExternalFlow.run(() => Share.shareXFiles(
          [XFile(copy.path)],
          text:
              'Old-style Church Connect backup. It only opens on the same phone/installation that created it.'));
      if (result.status == ShareResultStatus.success) {
        await DB.instance.audit('Backup', 'Legacy database backup');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Backup failed: $e');
    }
  }

  Future<void> _exportMembersCsv() async {
    try {
      final rows = await DB.instance.rows(
          'SELECT member_no,first_name,last_name,phone,email,address,birth_date,joined_date,status FROM members '
          'ORDER BY last_name COLLATE NOCASE, first_name COLLATE NOCASE');
      const keys = [
        'member_no',
        'first_name',
        'last_name',
        'phone',
        'email',
        'address',
        'birth_date',
        'joined_date',
        'status'
      ];
      final csv = const ListToCsvConverter().convert([
        [
          'Member ID',
          'First name',
          'Last name',
          'Phone',
          'Email',
          'Address',
          'Birth date',
          'Joined date',
          'Status'
        ],
        ...rows.map((r) => keys.map((k) => csvSafe(r[k])).toList()),
      ]);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'church_members_${today()}.csv'));
      await file.writeAsString('\uFEFF$csv', flush: true);
      final result = await ExternalFlow.run(() => Share.shareXFiles(
          [XFile(file.path)],
          text: 'Church member directory export (not encrypted)'));
      if (result.status == ShareResultStatus.success) {
        await DB.instance.audit('Exported', 'Member directory');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appOn = appPinSet ?? false;
    final pastoralOn = pastoralPinSet ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & security')),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
          children: [
            const SectionHeading('App lock'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const IconSquare(Icons.lock_outline),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('App lock PIN',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5)),
                                Text(
                                  appPinSet == null
                                      ? 'Checking…'
                                      : appOn
                                          ? 'On — asked when the app opens and after a minute in the background.'
                                          : 'Off — anyone holding the unlocked phone can open the records.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ]),
                        ),
                        StatusPill(appOn ? 'ON' : 'OFF',
                            background: appOn
                                ? const Color(0xFFE2F1E7)
                                : const Color(0xFFECEFF3),
                            foreground: appOn ? CC.success : CC.muted),
                      ]),
                      const SizedBox(height: 14),
                      if (!appOn)
                        FilledButton.icon(
                            onPressed: _enableAppLock,
                            icon: const Icon(Icons.lock_outline),
                            label: const Text('Turn on app lock')),
                      if (appOn) ...[
                        OutlinedButton(
                            onPressed: _changeAppLock,
                            child: const Text('Change app PIN')),
                        const SizedBox(height: 8),
                        TextButton(
                            onPressed: _disableAppLock,
                            child: const Text('Turn off app lock',
                                style: TextStyle(color: CC.danger))),
                      ],
                      const SizedBox(height: 6),
                      const Text(
                        'Forgotten app PIN: there is no reset. Clear the app data, then restore your portable password backup.',
                        style: TextStyle(fontSize: 12, color: CC.muted),
                      ),
                    ]),
              ),
            ),
            const SizedBox(height: 8),
            const SectionHeading('Pastoral PIN'),
            MenuTile(
              icon: Icons.lock_person_outlined,
              title: pastoralOn ? 'Change pastoral PIN' : 'Set pastoral PIN',
              subtitle: pastoralOn
                  ? 'Protects only the confidential pastoral notes (separate from the app PIN).'
                  : 'Not set yet — pastoral notes ask you to create one first.',
              onTap: _pastoralPinAction,
            ),
            const SizedBox(height: 8),
            const SectionHeading('Backup & restore'),
            MenuTile(
              icon: Icons.enhanced_encryption_outlined,
              title: 'Create portable backup',
              subtitle:
                  'Password-protected file that restores on any phone. Recommended.',
              onTap: _exportPortableBackup,
            ),
            MenuTile(
              icon: Icons.restore_outlined,
              title: 'Restore from backup',
              subtitle:
                  'Open a portable (.ccbackup) file, or an old same-phone (.db) backup.',
              onTap: _restoreBackup,
            ),
            MenuTile(
              icon: Icons.history_outlined,
              title: 'Old-style backup (.db)',
              subtitle: 'Same phone only — cannot move records to a new phone.',
              onTap: _exportLegacyBackup,
            ),
            const SizedBox(height: 8),
            const SectionHeading('Export'),
            MenuTile(
              icon: Icons.file_download_outlined,
              title: 'Export member directory (CSV)',
              subtitle:
                  'Plain spreadsheet file — not encrypted. Share carefully.',
              onTap: _exportMembersCsv,
            ),
            const SizedBox(height: 10),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'How protection works: records live in an encrypted database on this phone. The portable backup is '
                  'separately encrypted with your backup password (AES-256-GCM), so it can move to a new phone. '
                  'PINs are stored only as salted hashes, never as the PIN itself. Nothing leaves the phone unless you share a file.',
                  style:
                      TextStyle(fontSize: 12.5, color: CC.muted, height: 1.45),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                  'Church Connect $kAppVersion • offline • no account, no ads',
                  style: TextStyle(fontSize: 12, color: CC.muted)),
            ),
          ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Lock screen: full-screen, blocks all data, back button cannot bypass.
// ---------------------------------------------------------------------------

class LockScreen extends StatefulWidget {
  final Future<PinCheckResult> Function(String pin) verify;
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.verify, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String pin = '';
  String? error;
  bool checking = false;
  DateTime? lockedUntil;

  bool get lockedOut =>
      lockedUntil != null && DateTime.now().isBefore(lockedUntil!);

  void _press(String digit) {
    if (checking || lockedOut || pin.length >= 6) return;
    setState(() {
      pin += digit;
      error = null;
    });
  }

  void _backspace() {
    if (checking || pin.isEmpty) return;
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  Future<void> _unlock() async {
    if (checking || lockedOut || pin.length < 4) return;
    setState(() => checking = true);
    final result = await widget.verify(pin);
    if (!mounted) return;
    if (result.status == PinCheck.ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      checking = false;
      pin = '';
      if (result.status == PinCheck.lockedOut) {
        lockedUntil = DateTime.now().add(result.wait);
        error =
            'Too many incorrect attempts. Wait ${result.wait.inSeconds} seconds, then try again.';
      } else {
        error = 'Incorrect PIN. Try again.';
      }
    });
    if (result.status == PinCheck.lockedOut) {
      Future<void>.delayed(result.wait, () {
        if (mounted) {
          setState(() {
            lockedUntil = null;
            error = null;
          });
        }
      });
    }
  }

  Widget _key(String label, {VoidCallback? onTap, IconData? icon}) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Center(
                child: icon != null
                    ? Icon(icon, color: Colors.white, size: 24)
                    : Text(label,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: CC.navyDeep,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 34, vertical: 24),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                  color: CC.gold.withValues(alpha: 0.6)),
                            ),
                            child: const Icon(Icons.church,
                                color: CC.gold, size: 40),
                          ),
                          const SizedBox(height: 18),
                          const Text('CHURCH CONNECT',
                              style: TextStyle(
                                  color: CC.gold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2.4)),
                          const SizedBox(height: 8),
                          const Text('Enter your app PIN',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          const Text(
                              'Records stay hidden until the PIN is entered.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white60, fontSize: 13)),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < 6; i++)
                                Container(
                                  width: 15,
                                  height: 15,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 7),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i < pin.length
                                        ? CC.gold
                                        : Colors.transparent,
                                    border: Border.all(
                                        color: i < pin.length
                                            ? CC.gold
                                            : Colors.white38,
                                        width: 1.6),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 38,
                            child: error == null
                                ? null
                                : Text(error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Color(0xFFF2B8B5),
                                        fontWeight: FontWeight.w600)),
                          ),
                          for (final row in [
                            ['1', '2', '3'],
                            ['4', '5', '6'],
                            ['7', '8', '9'],
                          ])
                            Row(children: [
                              for (final d in row)
                                _key(d, onTap: () => _press(d))
                            ]),
                          Row(children: [
                            const Expanded(child: SizedBox()),
                            _key('0', onTap: () => _press('0')),
                            _key('',
                                icon: Icons.backspace_outlined,
                                onTap: _backspace),
                          ]),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: CC.gold,
                                foregroundColor: CC.navyDeep,
                                minimumSize: const Size(0, 52),
                              ),
                              onPressed:
                                  (checking || lockedOut || pin.length < 4)
                                      ? null
                                      : _unlock,
                              child: Text(checking ? 'Checking…' : 'Unlock'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Forgot the PIN? There is no reset. Clear the app data, then restore your portable password backup.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white38,
                                fontSize: 11.5,
                                height: 1.4),
                          ),
                        ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
