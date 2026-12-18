part of '../main.dart';

// ---------------------------------------------------------------------------
// Attendance, giving, events (v1.1.0 recomposition)
// ---------------------------------------------------------------------------

const kServices = [
  'Sunday Service',
  'Prayer Meeting',
  'Youth Meeting',
  'Bible Study',
  'Special Event'
];

class AttendanceData {
  final List<Map<String, Object?>> members;
  final Map<int, bool> marks;
  const AttendanceData(this.members, this.marks);
}

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  DateTime selected = DateTime.now();
  String event = kServices.first;

  String get dateStr => DateFormat('yyyy-MM-dd').format(selected);

  Future<AttendanceData> load() async {
    final members = await DB.instance.rows(
        "SELECT id,first_name,last_name FROM members WHERE status='Active' "
        'ORDER BY last_name COLLATE NOCASE, first_name COLLATE NOCASE');
    final marks = await DB.instance.rows(
        'SELECT member_id,present FROM attendance WHERE event_name=? AND attendance_date=?',
        [event, dateStr]);
    final byMember = <int, bool>{};
    for (final r in marks) {
      byMember[r['member_id'] as int] = r['present'] == 1;
    }
    return AttendanceData(members, byMember);
  }

  Future<void> pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: selected,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d != null && mounted) setState(() => selected = d);
  }

  Widget _markButton(
          String label, bool selectedState, Color color, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selectedState ? color : const Color(0xFFF0EEE7),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selectedState ? Colors.white : CC.muted)),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        const PageHeader(
          eyebrow: 'Services',
          title: 'Attendance',
          subtitle: 'Mark who is present at each service or meeting.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Row(children: [
                  const IconSquare(Icons.calendar_month_outlined, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(DateFormat('EEEE').format(selected),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15)),
                          Text(DateFormat('d MMMM yyyy').format(selected),
                              style: Theme.of(context).textTheme.bodySmall),
                        ]),
                  ),
                  OutlinedButton(
                      onPressed: pickDate, child: const Text('Change')),
                ]),
                const SizedBox(height: 12),
                PickerField<String>(
                  label: 'Service / meeting',
                  value: event,
                  items: kServices
                      .map((e) =>
                          DropdownMenuItem<String>(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => event = v ?? event),
                ),
              ]),
            ),
          ),
        ),
        Expanded(
          child: DbBuilder<AttendanceData>(
            load: load,
            builder: (c, d) {
              if (d.members.isEmpty) {
                return const EmptyState(
                    'No active members',
                    'Add members before taking attendance.',
                    Icons.fact_check_outlined);
              }
              final present =
                  d.members.where((m) => d.marks[m['id']] == true).length;
              final fraction =
                  d.members.isEmpty ? 0.0 : present / d.members.length;
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                itemCount: d.members.length + 1,
                itemBuilder: (c, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text('$present of ${d.members.length} present',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15)),
                              const Spacer(),
                              Text('${(fraction * 100).round()}%',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: CC.goldDark)),
                            ]),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: fraction,
                                minHeight: 9,
                                backgroundColor: const Color(0xFFEDE8DA),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    CC.gold),
                              ),
                            ),
                          ]),
                    );
                  }
                  final m = d.members[i - 1];
                  final id = m['id'] as int;
                  final marked = d.marks.containsKey(id);
                  final isPresent = d.marks[id] ?? false;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(children: [
                        InitialsAvatar(
                            initialsOf(m['first_name'].toString(),
                                m['last_name'].toString()),
                            radius: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m['first_name']} ${m['last_name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                Text(
                                    !marked
                                        ? 'Not marked yet'
                                        : (isPresent ? 'Present' : 'Absent'),
                                    style: Theme.of(c).textTheme.bodySmall),
                              ]),
                        ),
                        _markButton(
                            'Present',
                            marked && isPresent,
                            CC.success,
                            () => DB.instance
                                .setAttendance(id, event, dateStr, true)),
                        const SizedBox(width: 6),
                        _markButton(
                            'Absent',
                            marked && !isPresent,
                            CC.danger,
                            () => DB.instance
                                .setAttendance(id, event, dateStr, false)),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]);
}

// ---------------------------------------------------------------------------
// Giving
// ---------------------------------------------------------------------------

class GivingSheet extends StatefulWidget {
  final List<Map<String, Object?>> members;
  const GivingSheet({super.key, required this.members});
  @override
  State<GivingSheet> createState() => _GivingSheetState();
}

class _GivingSheetState extends State<GivingSheet> {
  final donor = TextEditingController();
  final amount = TextEditingController();
  final notes = TextEditingController();
  String category = 'General';
  String currency = 'PKR';
  DateTime date = DateTime.now();
  int? memberId;
  String? amountError;

  @override
  void dispose() {
    donor.dispose();
    amount.dispose();
    notes.dispose();
    super.dispose();
  }

  void submit() {
    final n = double.tryParse(amount.text.trim().replaceAll(',', ''));
    if (n == null || !n.isFinite || n <= 0) {
      setState(() => amountError = 'Enter an amount greater than 0');
      return;
    }
    Navigator.pop(context, <String, Object?>{
      'member_id': memberId,
      'donor_name': textOrNull(donor.text),
      'amount': n,
      'currency': currency,
      'donation_date': DateFormat('yyyy-MM-dd').format(date),
      'category': category,
      'notes': textOrNull(notes.text),
    });
  }

  Future<void> pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d != null && mounted) setState(() => date = d);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                          color: CC.border,
                          borderRadius: BorderRadius.circular(3))),
                ),
                const SizedBox(height: 16),
                Text('Record giving',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                    'Private finance record. Limit access to authorised staff.',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                TextField(
                  controller: amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800),
                  decoration: InputDecoration(
                      labelText: 'Amount',
                      errorText: amountError,
                      prefixIcon: const Icon(Icons.payments_outlined)),
                  onChanged: (_) {
                    if (amountError != null) setState(() => amountError = null);
                  },
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: PickerField<String>(
                      label: 'Currency',
                      value: currency,
                      items: ['PKR', 'USD', 'GBP', 'EUR']
                          .map((x) => DropdownMenuItem<String>(
                              value: x, child: Text(x)))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => currency = v ?? currency),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PickerField<String>(
                      label: 'Category',
                      value: category,
                      items: [
                        'General',
                        'Tithe',
                        'Offering',
                        'Building Fund',
                        'Missions',
                        'Other'
                      ]
                          .map((x) => DropdownMenuItem<String>(
                              value: x, child: Text(x)))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => category = v ?? category),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                    controller: donor,
                    decoration: const InputDecoration(labelText: 'Donor name')),
                const SizedBox(height: 12),
                PickerField<int?>(
                  label: 'Link member (optional)',
                  value: memberId,
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('Not linked')),
                    ...widget.members.map((m) => DropdownMenuItem<int?>(
                        value: m['id'] as int,
                        child: Text('${m['first_name']} ${m['last_name']}'))),
                  ],
                  onChanged: (v) => setState(() => memberId = v),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(DateFormat('EEEE, d MMM yyyy').format(date)),
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: notes,
                    decoration: const InputDecoration(labelText: 'Notes')),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: submit, child: const Text('Save giving record')),
                const SizedBox(height: 8),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
              ]),
        ),
      ),
    );
  }
}

class DonationsPage extends StatelessWidget {
  const DonationsPage({super.key});

  Future<List<Map<String, Object?>>> load() => DB.instance.rows(
      'SELECT d.*, m.first_name AS m_first, m.last_name AS m_last FROM donations d '
      'LEFT JOIN members m ON m.id=d.member_id ORDER BY d.donation_date DESC, d.id DESC');

  Future<void> add(BuildContext context) async {
    final members = await DB.instance.rows(
        'SELECT id,first_name,last_name FROM members ORDER BY first_name COLLATE NOCASE, last_name COLLATE NOCASE');
    if (!context.mounted) return;
    final data = await showModalBottomSheet<Map<String, Object?>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GivingSheet(members: members),
    );
    if (data == null) return;
    final id = await DB.instance.insert('donations', data);
    await DB.instance.audit('Created', 'Donation', recordId: id);
  }

  String donorLabel(Map<String, Object?> r) {
    if (hasText(r['donor_name'])) return r['donor_name'].toString().trim();
    final linked = '${r['m_first'] ?? ''} ${r['m_last'] ?? ''}'.trim();
    return linked.isEmpty ? 'Anonymous' : linked;
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        PageHeader(
          eyebrow: 'Finance',
          title: 'Giving',
          subtitle: 'Private giving records for authorised finance staff.',
          action: FilledButton.icon(
            onPressed: () => add(context),
            icon: const Icon(Icons.add, size: 19),
            label: const Text('Record'),
          ),
        ),
        Expanded(
          child: DbBuilder<List<Map<String, Object?>>>(
            load: load,
            builder: (c, l) {
              if (l.isEmpty) {
                return EmptyState(
                    'No giving records yet',
                    'Recorded tithes and offerings will appear here.',
                    Icons.volunteer_activism_outlined,
                    actionLabel: 'Record giving',
                    onAction: () => add(context));
              }
              final totals = <String, double>{};
              for (final row in l) {
                final cur = (row['currency'] ?? 'PKR').toString();
                totals[cur] = (totals[cur] ?? 0) +
                    ((row['amount'] as num?)?.toDouble() ?? 0);
              }
              return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [CC.navySoft, CC.navyDeep],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('RECORDED GIVING',
                                style: TextStyle(
                                    color: CC.gold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.8)),
                            const SizedBox(height: 10),
                            ...totals.entries.map((e) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(money(e.value, e.key),
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 27,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                )),
                            const SizedBox(height: 6),
                            Text(
                                '${l.length} ${l.length == 1 ? 'record' : 'records'} • currencies kept separate, no conversion',
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 12)),
                          ]),
                    ),
                    const SizedBox(height: 16),
                    const SectionHeading('Recent records'),
                    ...l.map((d) => Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            leading: const IconSquare(
                                Icons.volunteer_activism_outlined),
                            title: Text(donorLabel(d),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${d['category']} • ${dateLabel(d['donation_date']?.toString())}'),
                            trailing:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(
                                  money(d['amount'],
                                      d['currency']?.toString() ?? 'PKR'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: CC.navy)),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: CC.muted),
                                onPressed: () => confirmDelete(
                                    context,
                                    () => DB.instance.deleteWithAudit(
                                        'donations',
                                        d['id'] as int,
                                        'Donation')),
                              ),
                            ]),
                          ),
                        )),
                  ]);
            },
          ),
        ),
      ]);
}

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------

class EventsData {
  final List<Map<String, Object?>> upcoming;
  final List<Map<String, Object?>> past;
  final List<Map<String, Object?>> birthdays;
  const EventsData(this.upcoming, this.past, this.birthdays);
}

class EventsPage extends StatelessWidget {
  const EventsPage({super.key});

  Future<EventsData> load() async {
    final all =
        await DB.instance.rows('SELECT * FROM events ORDER BY event_date, id');
    final t = today();
    final upcoming = all
        .where((e) => (e['event_date'] ?? '').toString().compareTo(t) >= 0)
        .toList();
    final past = all
        .where((e) => (e['event_date'] ?? '').toString().compareTo(t) < 0)
        .toList()
        .reversed
        .toList();
    final birthdays = await DB.instance.rows(
        "SELECT first_name,last_name,birth_date FROM members WHERE birth_date IS NOT NULL AND birth_date!=''");
    return EventsData(upcoming, past, upcomingByDate(birthdays, 'birth_date'));
  }

  Future<void> add(BuildContext context) async {
    final v = await askFields(
        context,
        'New event',
        [
          FieldSpec('Event title', required: true),
          FieldSpec('Date', required: true, isDate: true, initial: today()),
          FieldSpec('Location'),
          FieldSpec('Details', lines: 3),
        ],
        saveLabel: 'Create event');
    if (v == null) return;
    final id = await DB.instance.insert('events', {
      'title': v[0],
      'event_date': v[1],
      'location': textOrNull(v[2]),
      'details': textOrNull(v[3]),
    });
    await DB.instance.audit('Created', 'Event', recordId: id);
  }

  Widget eventTile(BuildContext context, Map<String, Object?> e) {
    final d = parseIsoDate(e['event_date']?.toString());
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 50,
          height: 54,
          decoration: BoxDecoration(
              color: CC.navy, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(d == null ? '--' : '${d.day}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: Colors.white)),
            Text(d == null ? '' : DateFormat('MMM').format(d).toUpperCase(),
                style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: CC.gold,
                    letterSpacing: 1)),
          ]),
        ),
        title: Text(e['title'].toString(),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          dateLabel(e['event_date']?.toString()),
          if (hasText(e['location'])) e['location'].toString(),
          if (hasText(e['details'])) e['details'].toString(),
        ].join(' • ')),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: CC.muted),
          onPressed: () => confirmDelete(
              context,
              () => DB.instance
                  .deleteWithAudit('events', e['id'] as int, 'Event')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Events & birthdays')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add event'),
        ),
        body: DbBuilder<EventsData>(
          load: load,
          builder: (c, d) {
            final nextBirthdays = d.birthdays.take(10).toList();
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                children: [
                  const SectionHeading('Upcoming events'),
                  if (d.upcoming.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'No upcoming events. Tap “Add event” to plan the next service or meeting.',
                            style: TextStyle(color: CC.muted)),
                      ),
                    ),
                  ...d.upcoming.map((e) => eventTile(context, e)),
                  const SizedBox(height: 10),
                  const SectionHeading('Next birthdays'),
                  if (nextBirthdays.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'Add birth dates to member profiles to see birthdays here.',
                            style: TextStyle(color: CC.muted)),
                      ),
                    ),
                  ...nextBirthdays.map((person) => Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          leading: const IconSquare(Icons.cake_outlined),
                          title: Text(
                              '${person['first_name']} ${person['last_name']}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              '${dateLabel(person['birth_date']?.toString())} • ${daysLabel(person['_days'])}'),
                        ),
                      )),
                  if (d.past.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const SectionHeading('Past events'),
                    ...d.past.map((e) => eventTile(context, e)),
                  ],
                ]);
          },
        ),
      );
}
