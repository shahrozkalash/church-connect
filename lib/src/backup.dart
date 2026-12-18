part of '../main.dart';

// ---------------------------------------------------------------------------
// Portable password-encrypted backup (v1.1.0)
//
// File format (JSON envelope, extension .ccbackup):
//   {
//     "format": "church-connect-backup", "version": 1,
//     "created_at": "...", "app_version": "1.1.0", "schema_version": 2,
//     "kdf":    {"name":"PBKDF2-HMAC-SHA256","iterations":600000,"salt":b64},
//     "cipher": {"name":"AES-256-GCM","nonce":b64},
//     "ciphertext": b64(ciphertext || 16-byte GCM tag)
//   }
// The envelope metadata is bound as AES-GCM additional authenticated data,
// so tampering with the header, salt, nonce or ciphertext all fail the tag
// check. The encrypted payload is JSON: every table, all rows.
// A backup restores on any phone/install with only its password.
// Forgotten password = backup cannot be opened. There is no recovery key.
// ---------------------------------------------------------------------------

const kBackupFormat = 'church-connect-backup';
const kBackupVersion = 1;
const kBackupIterations =
    600000; // OWASP recommendation for PBKDF2-HMAC-SHA256.

/// Every table carried in a portable backup, in restore (dependency) order.
const kBackupTables = <String>[
  'families',
  'members',
  'attendance',
  'donations',
  'events',
  'visitors',
  'departments',
  'department_members',
  'pastoral_records',
  'audit_log',
];

/// Column whitelist per table: a restore never writes unexpected columns.
const kTableColumns = <String, List<String>>{
  'families': ['id', 'family_name', 'address', 'notes'],
  'members': [
    'id',
    'member_no',
    'first_name',
    'last_name',
    'phone',
    'email',
    'address',
    'birth_date',
    'joined_date',
    'status',
    'notes',
    'family_id'
  ],
  'attendance': [
    'id',
    'member_id',
    'event_name',
    'attendance_date',
    'present',
    'notes'
  ],
  'donations': [
    'id',
    'member_id',
    'donor_name',
    'amount',
    'currency',
    'donation_date',
    'category',
    'notes'
  ],
  'events': ['id', 'title', 'event_date', 'location', 'details'],
  'visitors': [
    'id',
    'full_name',
    'phone',
    'visit_date',
    'invited_by',
    'follow_up',
    'notes'
  ],
  'departments': ['id', 'name', 'leader', 'description'],
  'department_members': ['id', 'department_id', 'member_id'],
  'pastoral_records': [
    'id',
    'person_name',
    'record_date',
    'category',
    'details',
    'follow_up_date',
    'status'
  ],
  'audit_log': [
    'id',
    'action',
    'record_type',
    'record_id',
    'details',
    'created_at'
  ],
};

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

class DecodedBackup {
  final DateTime? createdAt;
  final String appVersion;
  final int schemaVersion;
  final Map<String, List<Map<String, Object?>>> tables;
  const DecodedBackup(
      this.createdAt, this.appVersion, this.schemaVersion, this.tables);

  Map<String, int> get counts =>
      {for (final e in tables.entries) e.key: e.value.length};
  int get totalRecords => tables.values.fold(0, (a, rows) => a + rows.length);
}

class PortableBackup {
  PortableBackup._();

  static String _aad({
    required String createdAt,
    required String appVersion,
    required int schemaVersion,
    required int iterations,
    required String saltB64,
    required String nonceB64,
  }) =>
      '$kBackupFormat|v$kBackupVersion|$createdAt|$appVersion|$schemaVersion|'
      'PBKDF2-HMAC-SHA256|$iterations|$saltB64|AES-256-GCM|$nonceB64';

  /// Encrypts [tables] into portable backup file bytes.
  /// [iterations] is overridable only so tests stay fast; the app always
  /// uses [kBackupIterations].
  static Future<List<int>> encrypt({
    required Map<String, List<Map<String, Object?>>> tables,
    required String password,
    int iterations = kBackupIterations,
    DateTime? createdAt,
    int schemaVersion = kSchemaVersion,
  }) async {
    if (password.isEmpty) {
      throw const BackupException('A backup password is required.');
    }
    final created = (createdAt ?? DateTime.now()).toIso8601String();
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final saltB64 = base64Encode(salt);
    final nonceB64 = base64Encode(nonce);
    final payload = jsonEncode({
      'schema_version': schemaVersion,
      'tables': tables,
    });
    final keyBytes = await _pbkdf2(password, salt, iterations);
    final cipher = AesGcm.with256bits();
    final box = await cipher.encrypt(
      utf8.encode(payload),
      secretKey: SecretKey(keyBytes),
      nonce: nonce,
      aad: utf8.encode(_aad(
        createdAt: created,
        appVersion: kAppVersion,
        schemaVersion: schemaVersion,
        iterations: iterations,
        saltB64: saltB64,
        nonceB64: nonceB64,
      )),
    );
    final envelope = {
      'format': kBackupFormat,
      'version': kBackupVersion,
      'created_at': created,
      'app_version': kAppVersion,
      'schema_version': schemaVersion,
      'kdf': {
        'name': 'PBKDF2-HMAC-SHA256',
        'iterations': iterations,
        'salt': saltB64
      },
      'cipher': {'name': 'AES-256-GCM', 'nonce': nonceB64},
      'ciphertext': base64Encode([...box.cipherText, ...box.mac.bytes]),
    };
    return utf8.encode(jsonEncode(envelope));
  }

  /// True when [bytes] look like a portable backup envelope (vs a legacy .db).
  static bool looksLikePortableBackup(List<int> bytes) {
    try {
      final text = utf8.decode(bytes.take(4096).toList(), allowMalformed: true);
      return text.contains('"$kBackupFormat"');
    } catch (_) {
      return false;
    }
  }

  /// Decrypts and fully validates a portable backup. Throws [BackupException]
  /// with a plain message on wrong password, tampering, truncation, unknown
  /// format or a newer schema. Never returns partial data.
  static Future<DecodedBackup> decrypt(List<int> bytes, String password) async {
    if (password.isEmpty) {
      throw const BackupException('Enter the backup password.');
    }
    Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>)
        throw const FormatException('not an object');
      envelope = decoded;
    } catch (_) {
      throw const BackupException(
          'This file is not a Church Connect portable backup, or it is damaged.');
    }
    if (envelope['format'] != kBackupFormat) {
      throw const BackupException(
          'This file is not a Church Connect portable backup.');
    }
    if (envelope['version'] != kBackupVersion) {
      throw const BackupException(
          'This backup was made by a newer version of the app. Update Church Connect, then restore.');
    }
    final schemaVersion = envelope['schema_version'];
    if (schemaVersion is! int || schemaVersion < 1) {
      throw const BackupException(
          'This backup file is damaged (missing schema version).');
    }
    if (schemaVersion > kSchemaVersion) {
      throw const BackupException(
          'This backup was made by a newer version of the app. Update Church Connect, then restore.');
    }
    final createdAtRaw = envelope['created_at']?.toString() ?? '';
    final appVersion = envelope['app_version']?.toString() ?? 'unknown';
    final kdf = envelope['kdf'];
    final cipherInfo = envelope['cipher'];
    if (kdf is! Map || cipherInfo is! Map) {
      throw const BackupException(
          'This backup file is damaged (missing encryption details).');
    }
    final iterations = kdf['iterations'];
    if (kdf['name'] != 'PBKDF2-HMAC-SHA256' ||
        iterations is! int ||
        iterations < 10000 ||
        iterations > 2000000) {
      throw const BackupException(
          'This backup file is damaged or uses unsupported encryption settings.');
    }
    if (cipherInfo['name'] != 'AES-256-GCM') {
      throw const BackupException(
          'This backup file uses unsupported encryption.');
    }
    List<int> salt, nonce, sealed;
    try {
      salt = base64Decode(kdf['salt'] as String);
      nonce = base64Decode(cipherInfo['nonce'] as String);
      sealed = base64Decode(envelope['ciphertext'] as String);
    } catch (_) {
      throw const BackupException(
          'This backup file is damaged (unreadable encryption data).');
    }
    if (salt.length != 16 || nonce.length != 12 || sealed.length <= 16) {
      throw const BackupException('This backup file is damaged or incomplete.');
    }
    final cipherText = sealed.sublist(0, sealed.length - 16);
    final mac = Mac(sealed.sublist(sealed.length - 16));
    final keyBytes = await _pbkdf2(password, salt, iterations);
    List<int> plain;
    try {
      plain = await AesGcm.with256bits().decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: SecretKey(keyBytes),
        aad: utf8.encode(_aad(
          createdAt: createdAtRaw,
          appVersion: appVersion,
          schemaVersion: schemaVersion,
          iterations: iterations,
          saltB64: kdf['salt'] as String,
          nonceB64: cipherInfo['nonce'] as String,
        )),
      );
    } on SecretBoxAuthenticationError {
      throw const BackupException(
          'Wrong password, or this backup file has been changed or damaged. Nothing was restored.');
    } catch (_) {
      throw const BackupException(
          'This backup could not be opened. Nothing was restored.');
    }

    // Validate the decrypted payload completely before anything is applied.
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map<String, dynamic>)
        throw const FormatException('not an object');
      payload = decoded;
    } catch (_) {
      throw const BackupException(
          'This backup file is damaged (unreadable contents). Nothing was restored.');
    }
    final payloadSchema = payload['schema_version'];
    if (payloadSchema is! int || payloadSchema > kSchemaVersion) {
      throw const BackupException(
          'This backup was made by a newer version of the app. Update Church Connect, then restore.');
    }
    final rawTables = payload['tables'];
    if (rawTables is! Map) {
      throw const BackupException(
          'This backup file is damaged (no records inside). Nothing was restored.');
    }
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in kBackupTables) {
      final rawRows = rawTables[table];
      if (rawRows == null) {
        tables[table] = const [];
        continue;
      }
      if (rawRows is! List) {
        throw BackupException(
            'This backup file is damaged ($table is not a list). Nothing was restored.');
      }
      final allowed = kTableColumns[table]!.toSet();
      final rows = <Map<String, Object?>>[];
      for (final raw in rawRows) {
        if (raw is! Map) {
          throw BackupException(
              'This backup file is damaged (bad $table record). Nothing was restored.');
        }
        final row = <String, Object?>{};
        for (final entry in raw.entries) {
          final column = entry.key.toString();
          if (!allowed.contains(column)) continue; // ignore unknown columns
          final value = entry.value;
          if (value != null && value is! num && value is! String) {
            throw BackupException(
                'This backup file is damaged (bad $table value). Nothing was restored.');
          }
          row[column] = value;
        }
        rows.add(row);
      }
      tables[table] = rows;
    }
    return DecodedBackup(
        DateTime.tryParse(createdAtRaw), appVersion, schemaVersion, tables);
  }
}
