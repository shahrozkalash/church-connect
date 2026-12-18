part of '../main.dart';

// ---------------------------------------------------------------------------
// Database layer. Schema version 2, unchanged from v1.0.2 so existing
// installs upgrade in place and keep every record.
// ---------------------------------------------------------------------------

class DB {
  DB._();
  static final instance = DB._();
  static const _dbFileName = 'church_records.db';
  static const _keyName = 'church_db_key';

  Database? _db;
  final _secure = const FlutterSecureStorage();

  /// Bumped after every write so every screen can reload its data.
  final ValueNotifier<int> changes = ValueNotifier<int>(0);

  Database get db {
    final d = _db;
    if (d == null) throw StateError('The database is not open.');
    return d;
  }

  void notifyChanged() => changes.value++;

  Future<String> dbPath() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, _dbFileName);
  }

  Future<void> init() async {
    final existing = _db;
    if (existing != null && existing.isOpen) return;
    await _open();
  }

  Future<void> _open() async {
    final path = await dbPath();
    final file = File(path);
    final hasData = await file.exists() && await file.length() > 0;
    final key = await _getOrCreateKey(hasData);
    _db = await openDatabase(
      path,
      password: key,
      version: kSchemaVersion,
      onCreate: (d, v) async {
        await d.execute('''CREATE TABLE members(
          id INTEGER PRIMARY KEY AUTOINCREMENT, member_no TEXT, first_name TEXT NOT NULL,
          last_name TEXT NOT NULL, phone TEXT, email TEXT, address TEXT, birth_date TEXT,
          joined_date TEXT, status TEXT DEFAULT 'Active', notes TEXT, family_id INTEGER)''');
        await d.execute('''CREATE TABLE families(
          id INTEGER PRIMARY KEY AUTOINCREMENT, family_name TEXT NOT NULL, address TEXT, notes TEXT)''');
        await d.execute('''CREATE TABLE attendance(
          id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL, event_name TEXT NOT NULL,
          attendance_date TEXT NOT NULL, present INTEGER NOT NULL DEFAULT 1, notes TEXT)''');
        await d.execute('''CREATE TABLE donations(
          id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER, donor_name TEXT,
          amount REAL NOT NULL, currency TEXT NOT NULL DEFAULT 'PKR', donation_date TEXT NOT NULL,
          category TEXT NOT NULL DEFAULT 'General', notes TEXT)''');
        await d.execute('''CREATE TABLE events(
          id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, event_date TEXT NOT NULL,
          location TEXT, details TEXT)''');
        await d.execute(
            'CREATE INDEX idx_members_name ON members(last_name, first_name)');
        await d.execute(
            'CREATE INDEX idx_attendance_date ON attendance(attendance_date)');
        await d.execute(
            'CREATE INDEX idx_donations_date ON donations(donation_date)');
        await _createExtraTables(d);
      },
      onUpgrade: (d, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createExtraTables(d);
      },
      onDowngrade: (d, oldVersion, newVersion) async {
        throw StateError('This backup was made by a newer version of the app '
            '(database version $oldVersion) and cannot be opened by this version.');
      },
    );
  }

  Future<void> _createExtraTables(Database d) async {
    await d.execute('''CREATE TABLE IF NOT EXISTS visitors(
      id INTEGER PRIMARY KEY AUTOINCREMENT, full_name TEXT NOT NULL, phone TEXT,
      visit_date TEXT NOT NULL, invited_by TEXT, follow_up TEXT, notes TEXT)''');
    await d.execute('''CREATE TABLE IF NOT EXISTS departments(
      id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, leader TEXT, description TEXT)''');
    await d.execute('''CREATE TABLE IF NOT EXISTS department_members(
      id INTEGER PRIMARY KEY AUTOINCREMENT, department_id INTEGER NOT NULL,
      member_id INTEGER NOT NULL, UNIQUE(department_id,member_id))''');
    await d.execute('''CREATE TABLE IF NOT EXISTS pastoral_records(
      id INTEGER PRIMARY KEY AUTOINCREMENT, person_name TEXT NOT NULL,
      record_date TEXT NOT NULL, category TEXT NOT NULL, details TEXT NOT NULL,
      follow_up_date TEXT, status TEXT NOT NULL DEFAULT 'Open')''');
    await d.execute('''CREATE TABLE IF NOT EXISTS audit_log(
      id INTEGER PRIMARY KEY AUTOINCREMENT, action TEXT NOT NULL,
      record_type TEXT NOT NULL, record_id INTEGER, details TEXT,
      created_at TEXT NOT NULL)''');
  }

  Future<String> _getOrCreateKey(bool databaseExists) async {
    var key = await _secure.read(key: _keyName);
    if (key == null) {
      if (databaseExists) {
        // Never invent a new key for an existing encrypted database: it could
        // not be opened with it and the original key would be lost for good.
        throw StateError(
            'A records database exists on this device but its encryption key is missing, '
            'so it cannot be opened. This can happen after app data, the device keystore or a cloud '
            'backup was restored or reset.');
      }
      key = base64UrlEncode(_randomBytes(32));
      await _secure.write(key: _keyName, value: key);
    }
    return key;
  }

  // -- generic helpers ------------------------------------------------------

  Future<List<Map<String, Object?>>> rows(String sql,
          [List<Object?> args = const []]) async =>
      db.rawQuery(sql, args);

  Future<int> count(String sql, [List<Object?> args = const []]) async =>
      Sqflite.firstIntValue(await rows(sql, args)) ?? 0;

  Future<int> insert(String table, Map<String, Object?> values) async {
    final id = await db.insert(table, values);
    notifyChanged();
    return id;
  }

  Future<int> update(String table, Map<String, Object?> values, int id) async {
    final n = await db.update(table, values, where: 'id=?', whereArgs: [id]);
    notifyChanged();
    return n;
  }

  Future<void> audit(String action, String type,
      {int? recordId, String? details}) async {
    await db.insert('audit_log', {
      'action': action,
      'record_type': type,
      'record_id': recordId,
      'details': details,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Deletes one row of a simple table (callers pass fixed table names) and logs it.
  Future<void> deleteWithAudit(String table, int id, String label) async {
    await db.delete(table, where: 'id=?', whereArgs: [id]);
    await audit('Deleted', label, recordId: id);
    notifyChanged();
  }

  // -- deletes that must keep related tables consistent ---------------------

  Future<void> deleteFamily(int id) async {
    await db.transaction((t) async {
      await t.update('members', {'family_id': null},
          where: 'family_id=?', whereArgs: [id]);
      await t.delete('families', where: 'id=?', whereArgs: [id]);
    });
    await audit('Deleted', 'Family', recordId: id);
    notifyChanged();
  }

  Future<void> deleteMember(int id) async {
    await db.transaction((t) async {
      await t.rawUpdate(
          "UPDATE donations SET donor_name=(SELECT first_name||' '||last_name FROM members WHERE id=?) "
          "WHERE member_id=? AND (donor_name IS NULL OR donor_name='')",
          [id, id]);
      await t.update('donations', {'member_id': null},
          where: 'member_id=?', whereArgs: [id]);
      await t.delete('attendance', where: 'member_id=?', whereArgs: [id]);
      await t
          .delete('department_members', where: 'member_id=?', whereArgs: [id]);
      await t.delete('members', where: 'id=?', whereArgs: [id]);
    });
    await audit('Deleted', 'Member', recordId: id);
    notifyChanged();
  }

  Future<void> deleteDepartment(int id) async {
    await db.transaction((t) async {
      await t.delete('department_members',
          where: 'department_id=?', whereArgs: [id]);
      await t.delete('departments', where: 'id=?', whereArgs: [id]);
    });
    await audit('Deleted', 'Department', recordId: id);
    notifyChanged();
  }

  Future<void> setDepartmentMember(
      int departmentId, int memberId, bool assigned) async {
    if (assigned) {
      await db.insert('department_members',
          {'department_id': departmentId, 'member_id': memberId},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete('department_members',
          where: 'department_id=? AND member_id=?',
          whereArgs: [departmentId, memberId]);
    }
    notifyChanged();
  }

  Future<void> setAttendance(
      int memberId, String event, String date, bool present) async {
    await db.transaction((t) async {
      final existing = await t.query('attendance',
          columns: ['id'],
          where: 'member_id=? AND event_name=? AND attendance_date=?',
          whereArgs: [memberId, event, date]);
      final data = <String, Object?>{
        'member_id': memberId,
        'event_name': event,
        'attendance_date': date,
        'present': present ? 1 : 0,
      };
      if (existing.isEmpty) {
        await t.insert('attendance', data);
      } else {
        await t.update('attendance', data,
            where: 'id=?', whereArgs: [existing.first['id']]);
      }
    });
    notifyChanged();
  }

  // -- portable backup ------------------------------------------------------

  /// Snapshot of every table for the portable backup payload.
  Future<Map<String, List<Map<String, Object?>>>> exportTables() async {
    final out = <String, List<Map<String, Object?>>>{};
    for (final table in kBackupTables) {
      final rows = await db.query(table, orderBy: 'id');
      out[table] = rows.map((r) => Map<String, Object?>.from(r)).toList();
    }
    return out;
  }

  /// Applies a validated portable backup all-or-nothing in one transaction.
  /// If any row fails, the transaction rolls back and current records stay.
  Future<void> applyPortableRestore(DecodedBackup backup) async {
    await db.transaction((t) async {
      for (final table in kBackupTables.reversed) {
        await t.delete(table);
      }
      for (final table in kBackupTables) {
        for (final row
            in backup.tables[table] ?? const <Map<String, Object?>>[]) {
          await t.insert(table, row);
        }
      }
      await t.insert('audit_log', {
        'action': 'Restored',
        'record_type': 'Portable backup',
        'details':
            'Backup created ${backup.createdAt?.toIso8601String() ?? 'unknown date'} '
                'by app ${backup.appVersion}; ${backup.totalRecords} records.',
        'created_at': DateTime.now().toIso8601String(),
      });
    });
    notifyChanged();
  }

  // -- legacy same-installation backup / restore ----------------------------

  Future<void> checkpoint() async {
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {
      // Not in WAL mode; nothing to flush.
    }
  }

  Future<void> _deleteSidecars(String path) async {
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final f = File('$path$suffix');
      if (await f.exists()) await f.delete();
    }
  }

  /// Replaces the live database with a legacy .db [source]. If anything goes
  /// wrong the previous database is put back.
  Future<void> restoreFrom(File source) async {
    if (!await source.exists() || await source.length() == 0) {
      throw StateError('The selected file is empty or missing.');
    }
    final path = await dbPath();
    final target = File(path);
    final safety = File('$path.pre_restore');

    final current = _db;
    if (current != null && current.isOpen) {
      await checkpoint();
      await current.close();
    }
    _db = null;

    try {
      if (await safety.exists()) await safety.delete();
      if (await target.exists()) await target.copy(safety.path);
      await _deleteSidecars(path);
      if (await target.exists()) await target.delete();
      await source.copy(path);
      await _open();
      await db.rawQuery('SELECT COUNT(*) FROM members');
      if (await safety.exists()) await safety.delete();
      await audit('Restored', 'Legacy database backup');
      notifyChanged();
    } catch (_) {
      final broken = _db;
      if (broken != null) {
        try {
          await broken.close();
        } catch (_) {}
        _db = null;
      }
      if (await safety.exists()) {
        await _deleteSidecars(path);
        if (await target.exists()) await target.delete();
        await safety.copy(path);
        await safety.delete();
      }
      await _open();
      notifyChanged();
      rethrow;
    }
  }
}
