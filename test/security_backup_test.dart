import 'dart:convert';

import 'package:church_member_manager/main.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements SecureStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

Map<String, List<Map<String, Object?>>> sampleTables() => {
      'families': [
        {
          'id': 1,
          'family_name': 'SecretFamilyName',
          'address': '1 Hidden Road',
          'notes': null
        },
      ],
      'members': [
        {
          'id': 7,
          'member_no': 'M-007',
          'first_name': 'Zebedee',
          'last_name': 'QureshiUnique',
          'phone': '+923001234567',
          'email': null,
          'address': null,
          'birth_date': '1990-05-04',
          'joined_date': '2020-01-05',
          'status': 'Active',
          'notes': 'private note',
          'family_id': 1,
        },
      ],
      'pastoral_records': [
        {
          'id': 3,
          'person_name': 'Zebedee QureshiUnique',
          'record_date': '2026-12-01',
          'category': 'Visit',
          'details': 'very confidential pastoral detail',
          'follow_up_date': null,
          'status': 'Open',
        },
      ],
    };

void main() {
  group('portable backup', () {
    // Low iteration count keeps tests fast; the app always uses 600,000.
    const testIterations = 20000;

    test('round-trip restores every table and record', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'correct horse battery',
          iterations: testIterations);
      final decoded =
          await PortableBackup.decrypt(bytes, 'correct horse battery');
      expect(decoded.schemaVersion, kSchemaVersion);
      expect(decoded.counts['members'], 1);
      expect(decoded.counts['families'], 1);
      expect(decoded.counts['pastoral_records'], 1);
      expect(decoded.tables['members']!.first['first_name'], 'Zebedee');
      expect(decoded.tables['members']!.first['family_id'], 1);
      // Tables absent from the payload come back empty, not missing.
      expect(decoded.tables['donations'], isEmpty);
    });

    test('exported bytes contain no plaintext record data', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'correct horse battery',
          iterations: testIterations);
      final text = utf8.decode(bytes);
      expect(text.contains('Zebedee'), isFalse);
      expect(text.contains('QureshiUnique'), isFalse);
      expect(text.contains('SecretFamilyName'), isFalse);
      expect(text.contains('confidential pastoral'), isFalse);
      expect(text.contains('+923001234567'), isFalse);
      expect(PortableBackup.looksLikePortableBackup(bytes), isTrue);
    });

    test('wrong password fails cleanly', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      await expectLater(
        PortableBackup.decrypt(bytes, 'wrong-password'),
        throwsA(isA<BackupException>()),
      );
    });

    test('empty password is rejected both ways', () async {
      await expectLater(
        PortableBackup.encrypt(
            tables: sampleTables(), password: '', iterations: testIterations),
        throwsA(isA<BackupException>()),
      );
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      await expectLater(
          PortableBackup.decrypt(bytes, ''), throwsA(isA<BackupException>()));
    });

    test('bit-flip tampering in ciphertext is detected', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final sealed = base64Decode(envelope['ciphertext'] as String);
      sealed[sealed.length ~/ 2] ^= 0x01;
      envelope['ciphertext'] = base64Encode(sealed);
      await expectLater(
        PortableBackup.decrypt(
            utf8.encode(jsonEncode(envelope)), 'right-password'),
        throwsA(isA<BackupException>()),
      );
    });

    test('tampering with header metadata is detected (AAD)', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      envelope['created_at'] = '2030-01-01T00:00:00.000';
      await expectLater(
        PortableBackup.decrypt(
            utf8.encode(jsonEncode(envelope)), 'right-password'),
        throwsA(isA<BackupException>()),
      );
    });

    test('truncated and garbage files fail cleanly', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      await expectLater(
        PortableBackup.decrypt(
            bytes.sublist(0, bytes.length ~/ 2), 'right-password'),
        throwsA(isA<BackupException>()),
      );
      await expectLater(
        PortableBackup.decrypt(
            utf8.encode('not a backup at all'), 'right-password'),
        throwsA(isA<BackupException>()),
      );
      expect(
          PortableBackup.looksLikePortableBackup(
              utf8.encode('SQLite format 3')),
          isFalse);
    });

    test('newer schema backup is refused', () async {
      final bytes = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations,
          schemaVersion: kSchemaVersion + 1);
      await expectLater(
        PortableBackup.decrypt(bytes, 'right-password'),
        throwsA(isA<BackupException>()),
      );
    });

    test('two exports of the same data differ (random salt and nonce)',
        () async {
      final a = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      final b = await PortableBackup.encrypt(
          tables: sampleTables(),
          password: 'right-password',
          iterations: testIterations);
      expect(a, isNot(equals(b)));
    });
  });

  group('PIN manager', () {
    test('set, verify, wrong PIN, change, clear', () async {
      final store = MemoryStore();
      final manager = PinManager(store, 'test_pin', iterations: 20000);
      expect(await manager.isSet(), isFalse);
      expect((await manager.check('1234')).status, PinCheck.notSet);

      await manager.setPin('2468');
      expect(await manager.isSet(), isTrue);
      // The stored value is a verifier, never the PIN itself.
      expect(store.data['test_pin']!.contains('2468'), isFalse);
      expect((await manager.check('2468')).status, PinCheck.ok);
      expect((await manager.check('0000')).status, PinCheck.wrong);

      await manager.setPin('135790');
      expect((await manager.check('2468')).status, PinCheck.wrong);
      expect((await manager.check('135790')).status, PinCheck.ok);

      await manager.clearPin();
      expect(await manager.isSet(), isFalse);
    });

    test(
        'legacy plaintext pastoral PIN verifies once and is upgraded to a hash',
        () async {
      final store = MemoryStore();
      store.data[kPastoralPinKey] = '112233';
      final manager = PinManager(store, kPastoralPinKey, iterations: 20000);
      expect((await manager.check('999999')).status, PinCheck.wrong);
      expect(store.data[kPastoralPinKey], '112233');
      expect((await manager.check('112233')).status, PinCheck.ok);
      // After the successful check the plaintext is gone.
      expect(store.data[kPastoralPinKey]!.contains('112233'), isFalse);
      expect(PinVerifier.tryDecode(store.data[kPastoralPinKey]), isNotNull);
      expect((await manager.check('112233')).status, PinCheck.ok);
    });

    test('backoff schedule grows and caps', () {
      expect(PinManager.lockoutFor(1), Duration.zero);
      expect(PinManager.lockoutFor(4), Duration.zero);
      expect(PinManager.lockoutFor(5), const Duration(seconds: 30));
      expect(PinManager.lockoutFor(6), const Duration(seconds: 60));
      expect(PinManager.lockoutFor(7), const Duration(seconds: 120));
      expect(PinManager.lockoutFor(20), const Duration(seconds: 300));
    });

    test('five wrong attempts lock the PIN, persisted in storage', () async {
      final store = MemoryStore();
      final manager = PinManager(store, 'test_pin', iterations: 20000);
      await manager.setPin('2468');
      for (var i = 0; i < 4; i++) {
        expect((await manager.check('0000')).status, PinCheck.wrong);
      }
      final fifth = await manager.check('0000');
      expect(fifth.status, PinCheck.lockedOut);
      expect(fifth.wait, const Duration(seconds: 30));
      // Even the correct PIN is refused during lockout, and a fresh manager
      // over the same storage (app restart) still sees the lockout.
      final restarted = PinManager(store, 'test_pin', iterations: 20000);
      expect((await restarted.check('2468')).status, PinCheck.lockedOut);
      expect(await restarted.remainingLockout(), greaterThan(Duration.zero));
    });
  });

  group('lock logic', () {
    final now = DateTime(2026, 12, 18, 12, 0);
    test('relocks after the grace period only', () {
      expect(
          shouldRelock(
              pinEnabled: true,
              backgroundedAt: now.subtract(const Duration(seconds: 59)),
              now: now),
          isFalse);
      expect(
          shouldRelock(
              pinEnabled: true,
              backgroundedAt: now.subtract(const Duration(seconds: 60)),
              now: now),
          isTrue);
      expect(
          shouldRelock(
              pinEnabled: true,
              backgroundedAt: now.subtract(const Duration(minutes: 10)),
              now: now),
          isTrue);
    });
    test(
        'never relocks when disabled, never backgrounded, or mid external flow',
        () {
      final longAgo = now.subtract(const Duration(hours: 1));
      expect(shouldRelock(pinEnabled: false, backgroundedAt: longAgo, now: now),
          isFalse);
      expect(shouldRelock(pinEnabled: true, backgroundedAt: null, now: now),
          isFalse);
      expect(
          shouldRelock(
              pinEnabled: true,
              backgroundedAt: longAgo,
              now: now,
              externalFlowActive: true),
          isFalse);
    });
  });
}
