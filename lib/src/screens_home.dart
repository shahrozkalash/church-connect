part of '../main.dart';

// ---------------------------------------------------------------------------
// Dashboard + More hub (v1.1.0 recomposition)
// ---------------------------------------------------------------------------

class DashboardData {
  final int members,
      activeMembers,
      families,
      presentToday,
      upcomingEvents,
      visitors;
  final List<Map<String, Object?>> givingToday;
  final Map<String, Object?>? nextEvent;
  final List<Map<String, Object?>> birthdays;
  const DashboardData(
      this.members,
      this.activeMembers,
      this.families,
      this.presentToday,
      this.upcomingEvents,
      this.visitors,
      this.givingToday,
      this.nextEvent,
      this.birthdays);
}

class Dashboard extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  const Dashboard({super.key, required this.onNavigate});

  Future<DashboardData> load() async {
    final db = DB.instance;
    final t = today();
    final events = await db.rows(
        'SELECT * FROM events WHERE event_date>=? ORDER BY event_date, id LIMIT 1',
        [t]);
    final birthdays = upcomingByDate(
        await db.rows(
            "SELECT first_name,last_name,birth_date FROM members WHERE birth_date IS NOT NULL AND birth_date!=''"),
        'birth_date');
    return DashboardData(
      await db.count('SELECT COUNT(*) FROM members'),
      await db.count("SELECT COUNT(*) FROM members WHERE status='Active'"),
      await db.count('SELECT COUNT(*) FROM families'),
      await db.count(
          'SELECT COUNT(DISTINCT member_id) FROM attendance WHERE attendance_date=? AND present=1',
          [t]),
      await db.count('SELECT COUNT(*) FROM events WHERE event_date>=?', [t]),
      await db.count('SELECT COUNT(*) FROM visitors'),
      await db.rows(
          'SELECT currency,SUM(amount) AS total FROM donations WHERE donation_date=? GROUP BY currency ORDER BY currency',
          [t]),
      events.isEmpty ? null : events.first,
      birthdays.take(3).toList(),
    );
  }

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Widget _quickAction(BuildContext context, IconData icon, String label,
          VoidCallback action) =>
      Expanded(
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(16),
          child: Column(children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                  color: CC.navy, borderRadius: BorderRadius.circular(17)),
              child: Icon(icon, color: CC.gold, size: 26),
            ),
            const SizedBox(height: 7),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: CC.ink)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => DbBuilder<DashboardData>(
        load: load,
        builder: (context, d) {
          final now = DateTime.now();
          final greeting = now.hour < 12
              ? 'Good morning'
              : (now.hour < 17 ? 'Good afternoon' : 'Good evening');
          return ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
              children: [
                // Hero header
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [CC.navySoft, CC.navyDeep],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: CC.gold.withValues(alpha: 0.55)),
                            ),
                            child: const Icon(Icons.church,
                                color: CC.gold, size: 26),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('CHURCH CONNECT',
                                      style: TextStyle(
                                          color: CC.gold,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 2)),
                                  SizedBox(height: 2),
                                  Text('Church administration',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600)),
                                ]),
                          ),
                          IconButton(
                            tooltip: 'Settings & security',
                            icon: const Icon(Icons.settings_outlined,
                                color: Colors.white),
                            onPressed: () =>
                                _push(context, const SettingsPage()),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        Text(greeting,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(DateFormat('EEEE, d MMMM yyyy').format(now),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13.5)),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: _heroStat(
                                  '${d.presentToday}', 'Present today'),
                            ),
                            Container(
                                width: 1, height: 34, color: Colors.white24),
                            Expanded(
                              child: _heroStat(
                                d.givingToday.isEmpty
                                    ? '—'
                                    : money(
                                        d.givingToday.first['total'],
                                        d.givingToday.first['currency']
                                                ?.toString() ??
                                            'PKR'),
                                'Giving today',
                              ),
                            ),
                            Container(
                                width: 1, height: 34, color: Colors.white24),
                            Expanded(
                                child: _heroStat(
                                    '${d.upcomingEvents}', 'Events ahead')),
                          ]),
                        ),
                      ]),
                ),
                const SizedBox(height: 20),
                const SectionHeading('Quick actions'),
                Card(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _quickAction(
                              context,
                              Icons.person_add_alt_1,
                              'Add member',
                              () => Navigator.push(
                                  context,
                                  MaterialPageRoute<bool>(
                                      builder: (_) => const MemberForm()))),
                          _quickAction(context, Icons.fact_check_outlined,
                              'Attendance', () => onNavigate(2)),
                          _quickAction(
                              context,
                              Icons.volunteer_activism_outlined,
                              'Record giving',
                              () => onNavigate(3)),
                          _quickAction(context, Icons.event_outlined, 'Events',
                              () => _push(context, const EventsPage())),
                        ]),
                  ),
                ),
                const SizedBox(height: 8),
                const SectionHeading('Church at a glance'),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.5,
                  children: [
                    StatTile(
                        label: 'Members (${d.activeMembers} active)',
                        value: '${d.members}',
                        icon: Icons.people_alt_outlined,
                        onTap: () => onNavigate(1)),
                    StatTile(
                        label: 'Families',
                        value: '${d.families}',
                        icon: Icons.family_restroom,
                        onTap: () => _push(context, const FamiliesPage())),
                    StatTile(
                        label: 'Visitors registered',
                        value: '${d.visitors}',
                        icon: Icons.person_search,
                        onTap: () => _push(context, const VisitorsPage())),
                    StatTile(
                        label: 'Upcoming events',
                        value: '${d.upcomingEvents}',
                        icon: Icons.event_available_outlined,
                        onTap: () => _push(context, const EventsPage())),
                  ],
                ),
                const SizedBox(height: 14),
                const SectionHeading('Coming up'),
                if (d.nextEvent == null && d.birthdays.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                          'No upcoming events or birthdays yet. Add an event, or add birth dates to member profiles.',
                          style: TextStyle(color: CC.muted)),
                    ),
                  ),
                if (d.nextEvent != null)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      leading: const IconSquare(Icons.event_outlined),
                      title: Text(d.nextEvent!['title'].toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          'Next event • ${dateLabel(d.nextEvent!['event_date']?.toString())}${hasText(d.nextEvent!['location']) ? ' • ${d.nextEvent!['location']}' : ''}'),
                      trailing:
                          const Icon(Icons.chevron_right, color: CC.muted),
                      onTap: () => _push(context, const EventsPage()),
                    ),
                  ),
                ...d.birthdays.map((person) => Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        leading: const IconSquare(Icons.cake_outlined),
                        title: Text(
                            '${person['first_name']} ${person['last_name']}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                            'Birthday ${daysLabel(person['_days'])} • ${dateLabel(person['birth_date']?.toString())}'),
                      ),
                    )),
                const SizedBox(height: 10),
                Card(
                  color: CC.navy,
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const Icon(Icons.shield_outlined,
                        color: CC.gold, size: 28),
                    title: const Text('Protect these records',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800)),
                    subtitle: const Text(
                        'Set an app PIN and keep a password backup that restores on any phone.',
                        style: TextStyle(color: Colors.white70)),
                    trailing: const Icon(Icons.chevron_right, color: CC.gold),
                    onTap: () => _push(context, const SettingsPage()),
                  ),
                ),
              ]);
        },
      );

  Widget _heroStat(String value, String label) => Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
      ]);
}

// ---------------------------------------------------------------------------
// More hub: every remaining area, grouped and named.
// ---------------------------------------------------------------------------

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  Future<List<int>> counts() => Future.wait([
        DB.instance.count('SELECT COUNT(*) FROM families'),
        DB.instance.count(
            'SELECT COUNT(*) FROM events WHERE event_date>=?', [today()]),
        DB.instance.count('SELECT COUNT(*) FROM visitors'),
        DB.instance.count('SELECT COUNT(*) FROM departments'),
        DB.instance.count('SELECT COUNT(*) FROM pastoral_records'),
      ]);

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => DbBuilder<List<int>>(
        load: counts,
        builder: (context, v) =>
            ListView(padding: const EdgeInsets.only(bottom: 26), children: [
          const PageHeader(
            eyebrow: 'Church Connect',
            title: 'More',
            subtitle: 'Families, events, ministries, reports and security.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeading('Church life'),
                  MenuTile(
                    icon: Icons.family_restroom,
                    title: 'Families',
                    subtitle: 'Households and linked members',
                    badge: '${v[0]}',
                    onTap: () => _push(context, const FamiliesPage()),
                  ),
                  MenuTile(
                    icon: Icons.event_outlined,
                    title: 'Events & birthdays',
                    subtitle: 'Services, meetings and celebrations',
                    badge: '${v[1]} ahead',
                    onTap: () => _push(context, const EventsPage()),
                  ),
                  MenuTile(
                    icon: Icons.person_search,
                    title: 'Visitor register',
                    subtitle: 'First-time visitors and follow-up',
                    badge: '${v[2]}',
                    onTap: () => _push(context, const VisitorsPage()),
                  ),
                  MenuTile(
                    icon: Icons.groups_2_outlined,
                    title: 'Departments & ministries',
                    subtitle: 'Teams and who serves in them',
                    badge: '${v[3]}',
                    onTap: () => _push(context, const DepartmentsPage()),
                  ),
                  MenuTile(
                    icon: Icons.lock_outline,
                    title: 'Pastoral records',
                    subtitle: 'Confidential notes, protected by their own PIN',
                    badge: '${v[4]}',
                    onTap: () => openPastoral(context),
                  ),
                  const SizedBox(height: 8),
                  const SectionHeading('Records & reports'),
                  MenuTile(
                    icon: Icons.bar_chart_outlined,
                    title: 'Reports',
                    subtitle:
                        'Membership, attendance, giving, birthdays, anniversaries',
                    onTap: () => _push(context, const ReportsPage()),
                  ),
                  MenuTile(
                    icon: Icons.history,
                    title: 'Activity log',
                    subtitle: 'Recent administrative activity',
                    onTap: () => _push(context, const ActivityPage()),
                  ),
                  const SizedBox(height: 8),
                  const SectionHeading('Settings & security'),
                  MenuTile(
                    icon: Icons.shield_outlined,
                    title: 'Settings, backup & app lock',
                    subtitle:
                        'Portable password backup, app PIN, pastoral PIN, export',
                    onTap: () => _push(context, const SettingsPage()),
                  ),
                  const SizedBox(height: 10),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Records stay on this phone in an encrypted database — no account, no cloud, no ads. '
                        'Keep a portable password backup somewhere safe so the records survive a lost phone.',
                        style: TextStyle(
                            fontSize: 12.5, color: CC.muted, height: 1.4),
                      ),
                    ),
                  ),
                ]),
          ),
        ]),
      );
}
