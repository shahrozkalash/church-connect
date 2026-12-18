part of '../main.dart';

// ---------------------------------------------------------------------------
// Members, member form, families (v1.1.0 recomposition)
// ---------------------------------------------------------------------------

class MembersPage extends StatefulWidget {
  const MembersPage({super.key});
  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  String query = '';
  String filter = 'All';

  Future<List<Map<String, Object?>>> load() {
    final q = '%${query.trim()}%';
    final statusClause = filter == 'All' ? '' : 'AND m.status=?';
    final args = <Object?>[q, q, q, q, if (filter != 'All') filter];
    return DB.instance.rows(
        '''SELECT m.*, f.family_name FROM members m LEFT JOIN families f ON f.id=m.family_id
        WHERE (m.first_name||' '||m.last_name LIKE ? OR IFNULL(m.member_no,'') LIKE ?
               OR IFNULL(m.phone,'') LIKE ? OR IFNULL(m.email,'') LIKE ?) $statusClause
        ORDER BY m.last_name COLLATE NOCASE, m.first_name COLLATE NOCASE''',
        args);
  }

  void open([Map<String, Object?>? member]) => Navigator.push(context,
      MaterialPageRoute<bool>(builder: (_) => MemberForm(member: member)));

  @override
  Widget build(BuildContext context) => Column(children: [
        PageHeader(
          eyebrow: 'Directory',
          title: 'Members',
          subtitle: 'Search, add and update member records.',
          action: FilledButton.icon(
            onPressed: () => open(),
            icon: const Icon(Icons.person_add_alt_1, size: 19),
            label: const Text('Add'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              hintText: 'Search name, member ID, phone or email',
              prefixIcon: Icon(Icons.search, color: CC.muted),
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              for (final f in ['All', 'Active', 'Inactive', 'Visitor'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: filter == f,
                    onSelected: (_) => setState(() => filter = f),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: DbBuilder<List<Map<String, Object?>>>(
            load: load,
            builder: (c, list) {
              if (list.isEmpty) {
                return query.trim().isEmpty && filter == 'All'
                    ? EmptyState(
                        'No members yet',
                        'Add your first member to start building the directory.',
                        Icons.people_outline,
                        actionLabel: 'Add member',
                        onAction: () => open())
                    : const EmptyState('No matches',
                        'Try a different search or filter.', Icons.search_off);
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
                itemCount: list.length + 1,
                itemBuilder: (c, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                          '${list.length} ${list.length == 1 ? 'member' : 'members'}',
                          style: Theme.of(c).textTheme.bodySmall),
                    );
                  }
                  final m = list[i - 1];
                  final name = '${m['first_name']} ${m['last_name']}';
                  final phone =
                      hasText(m['phone']) ? m['phone'].toString() : 'No phone';
                  final family = hasText(m['family_name'])
                      ? m['family_name'].toString()
                      : 'No family';
                  final status = (m['status'] ?? 'Active').toString();
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      leading: InitialsAvatar(initialsOf(
                          m['first_name'].toString(),
                          m['last_name'].toString())),
                      title: Row(children: [
                        Expanded(
                          child: Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                        StatusPill.forStatus(status),
                      ]),
                      subtitle: Text(
                          '${hasText(m['member_no']) ? '${m['member_no']} • ' : ''}$phone • $family',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      trailing:
                          const Icon(Icons.chevron_right, color: CC.muted),
                      onTap: () => open(m),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]);
}

class MemberForm extends StatefulWidget {
  final Map<String, Object?>? member;
  const MemberForm({super.key, this.member});
  @override
  State<MemberForm> createState() => _MemberFormState();
}

class _MemberFormState extends State<MemberForm> {
  final form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> fields = {
    for (final k in [
      'member_no',
      'first_name',
      'last_name',
      'phone',
      'email',
      'address',
      'birth_date',
      'joined_date',
      'notes'
    ])
      k: TextEditingController()
  };
  int? familyId;
  String status = 'Active';
  List<Map<String, Object?>> families = [];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    if (m != null) {
      for (final e in fields.entries) {
        e.value.text = (m[e.key] ?? '').toString();
      }
      familyId = m['family_id'] as int?;
      status = (m['status'] ?? 'Active').toString();
    }
    loadFamilies();
  }

  Future<void> loadFamilies() async {
    final list = await DB.instance
        .rows('SELECT * FROM families ORDER BY family_name COLLATE NOCASE');
    if (!mounted) return;
    setState(() {
      families = list;
      if (familyId != null && !families.any((f) => f['id'] == familyId))
        familyId = null;
    });
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(String key, String label,
          {bool required = false,
          int lines = 1,
          TextInputType? type,
          String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: fields[key],
          maxLines: lines,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) return 'Required';
            return validator?.call(v);
          },
        ),
      );

  Widget dateField(String key, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: fields[key],
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: '$label (YYYY-MM-DD)',
            suffixIcon: IconButton(
                icon: const Icon(Icons.calendar_month),
                onPressed: () => pickDate(key)),
          ),
          validator: optionalDateError,
        ),
      );

  Future<void> pickDate(String key) async {
    final ctrl = fields[key]!;
    final v = await pickIsoDate(context, ctrl.text);
    if (v != null) ctrl.text = v;
  }

  String? emailError(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)
        ? null
        : 'Enter a valid email';
  }

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionHeading(title),
            ...children,
          ]),
        ),
      );

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() => saving = true);
    final memberNo = textOrNull(fields['member_no']!.text);
    if (memberNo != null) {
      final existingId = widget.member?['id'];
      final clash = await DB.instance.count(
          'SELECT COUNT(*) FROM members WHERE member_no COLLATE NOCASE = ? AND id IS NOT ?',
          [memberNo, existingId]);
      if (clash > 0) {
        if (mounted) {
          setState(() => saving = false);
          showSnack(context,
              'Member ID "$memberNo" is already used by another member.');
        }
        return;
      }
    }
    final data = <String, Object?>{
      for (final e in fields.entries) e.key: textOrNull(e.value.text),
      'family_id': familyId,
      'status': status,
    };
    try {
      final existing = widget.member;
      if (existing == null) {
        final id = await DB.instance.insert('members', data);
        await DB.instance.audit('Created', 'Member', recordId: id);
      } else {
        final id = existing['id'] as int;
        await DB.instance.update('members', data, id);
        await DB.instance.audit('Updated', 'Member', recordId: id);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        showSnack(context, 'Could not save member: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.member;
    return Scaffold(
      appBar:
          AppBar(title: Text(existing == null ? 'Add member' : 'Edit member')),
      body: Form(
        key: form,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
            children: [
              _section('Identity', [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                      child: field('first_name', 'First name', required: true)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: field('last_name', 'Last name', required: true)),
                ]),
                field('member_no', 'Member ID (optional)'),
                dateField('birth_date', 'Birth date'),
              ]),
              _section('Contact', [
                field('phone', 'Phone number', type: TextInputType.phone),
                field('email', 'Email',
                    type: TextInputType.emailAddress, validator: emailError),
                field('address', 'Address', lines: 2),
              ]),
              _section('Church life', [
                dateField('joined_date', 'Membership date'),
                PickerField<int?>(
                  label: 'Family',
                  value: familyId,
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('No family')),
                    ...families.map((f) => DropdownMenuItem<int?>(
                        value: f['id'] as int,
                        child: Text(f['family_name'].toString()))),
                  ],
                  onChanged: (v) => setState(() => familyId = v),
                ),
                const SizedBox(height: 12),
                PickerField<String>(
                  label: 'Status',
                  value: status,
                  items: ['Active', 'Inactive', 'Visitor']
                      .map((v) =>
                          DropdownMenuItem<String>(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => setState(() => status = v ?? 'Active'),
                ),
                const SizedBox(height: 12),
              ]),
              _section('Notes', [
                field('notes', 'Notes', lines: 3),
              ]),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: saving ? null : save,
                icon: const Icon(Icons.check),
                label: Text(saving ? 'Saving…' : 'Save member'),
              ),
              if (existing != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline, color: CC.danger),
                    label: const Text('Delete member',
                        style: TextStyle(color: CC.danger)),
                    onPressed: () => confirmDelete(
                      context,
                      () async {
                        await DB.instance.deleteMember(existing['id'] as int);
                        if (mounted) Navigator.pop(context, true);
                      },
                      title: 'Delete member?',
                      message:
                          'This also removes the member’s attendance marks and department assignments. Giving records are kept.',
                    ),
                  ),
                ),
            ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Families
// ---------------------------------------------------------------------------

class FamiliesPage extends StatelessWidget {
  const FamiliesPage({super.key});

  Future<List<Map<String, Object?>>> load() => DB.instance.rows(
      'SELECT f.*,COUNT(m.id) AS members_count FROM families f LEFT JOIN members m ON m.family_id=f.id '
      'GROUP BY f.id ORDER BY f.family_name COLLATE NOCASE');

  Future<void> add(BuildContext context) async {
    final v = await askFields(
        context,
        'New family',
        [
          FieldSpec('Family name', required: true),
          FieldSpec('Address'),
          FieldSpec('Notes', lines: 2),
        ],
        saveLabel: 'Create family');
    if (v == null) return;
    final id = await DB.instance.insert('families', {
      'family_name': v[0],
      'address': textOrNull(v[1]),
      'notes': textOrNull(v[2])
    });
    await DB.instance.audit('Created', 'Family', recordId: id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Families')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => add(context),
          icon: const Icon(Icons.add),
          label: const Text('Add family'),
        ),
        body: DbBuilder<List<Map<String, Object?>>>(
          load: load,
          builder: (c, l) {
            if (l.isEmpty) {
              return EmptyState(
                  'No families yet',
                  'Create a family, then link members to it from their profile.',
                  Icons.family_restroom,
                  actionLabel: 'Add family',
                  onAction: () => add(context));
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                children: [
                  Text(
                      '${l.length} ${l.length == 1 ? 'family' : 'families'} • households in the directory',
                      style: Theme.of(c).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  ...l.map((f) {
                    final count = f['members_count'] as int? ?? 0;
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading: const IconSquare(Icons.home_outlined),
                        title: Text(f['family_name'].toString(),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          if (hasText(f['address'])) f['address'].toString(),
                          if (hasText(f['notes'])) f['notes'].toString(),
                        ].join('\n')),
                        trailing:
                            Row(mainAxisSize: MainAxisSize.min, children: [
                          StatusPill(
                              '$count ${count == 1 ? 'member' : 'members'}'),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: CC.muted),
                            onPressed: () => confirmDelete(
                              context,
                              () => DB.instance.deleteFamily(f['id'] as int),
                              title: 'Delete family?',
                              message:
                                  'Linked members are kept but will no longer belong to a family.',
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
