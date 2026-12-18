part of '../main.dart';

// ---------------------------------------------------------------------------
// Security: PIN verifiers (salted PBKDF2), attempt backoff, app-lock logic.
//
// PINs are never stored in plain text. Only a salted PBKDF2-HMAC-SHA256
// verifier is kept, inside flutter_secure_storage (Android Keystore /
// iOS Keychain). There is deliberately no reset/backdoor: a forgotten app
// PIN means clearing app data and restoring the portable backup.
// ---------------------------------------------------------------------------

/// Storage abstraction so PIN logic is unit-testable without a device.
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore();
  static const _s = FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

const kAppPinKey = 'app_lock_pin_verifier';
const kPastoralPinKey = 'pastoral_access_pin';
const kPinIterations = 120000;

List<int> _randomBytes(int n) {
  final r = Random.secure();
  return List<int>.generate(n, (_) => r.nextInt(256));
}

Future<List<int>> _pbkdf2(String secret, List<int> salt, int iterations,
    {int bits = 256}) async {
  final kdf =
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: bits);
  final key = await kdf.deriveKeyFromPassword(password: secret, nonce: salt);
  return key.extractBytes();
}

/// Constant-time comparison so verifier checks do not leak via timing.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// A salted slow-hash verifier for a PIN. Serialised as JSON; never the PIN.
class PinVerifier {
  final List<int> salt;
  final List<int> hash;
  final int iterations;
  const PinVerifier(this.salt, this.hash, this.iterations);

  static Future<PinVerifier> create(String pin,
      {int iterations = kPinIterations}) async {
    final salt = _randomBytes(16);
    final hash = await _pbkdf2(pin, salt, iterations);
    return PinVerifier(salt, hash, iterations);
  }

  Future<bool> matches(String pin) async {
    final candidate = await _pbkdf2(pin, salt, iterations);
    return constantTimeEquals(candidate, hash);
  }

  String encode() => jsonEncode({
        'v': 1,
        'kdf': 'PBKDF2-HMAC-SHA256',
        'iterations': iterations,
        'salt': base64Encode(salt),
        'hash': base64Encode(hash),
      });

  static PinVerifier? tryDecode(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['v'] != 1) return null;
      final iterations = m['iterations'];
      if (iterations is! int || iterations < 1000 || iterations > 2000000)
        return null;
      return PinVerifier(base64Decode(m['salt'] as String),
          base64Decode(m['hash'] as String), iterations);
    } catch (_) {
      return null;
    }
  }
}

enum PinCheck { ok, wrong, lockedOut, notSet }

class PinCheckResult {
  final PinCheck status;
  final Duration wait;
  const PinCheckResult(this.status, [this.wait = Duration.zero]);
}

/// Manages one PIN (app lock or pastoral) with persisted failure backoff.
///
/// After 5 wrong attempts the PIN locks for 30s, doubling on each further
/// failure up to 5 minutes. Counters live in secure storage, so restarting
/// the app does not reset them (a v1.0.2 pastoral-PIN weakness, now fixed).
class PinManager {
  final SecureStore store;
  final String key;
  final int iterations;
  PinManager(this.store, this.key, {this.iterations = kPinIterations});

  String get _failKey => '${key}_failures';
  String get _untilKey => '${key}_locked_until';

  Future<bool> isSet() async => (await store.read(key)) != null;

  Future<void> setPin(String pin) async {
    final verifier = await PinVerifier.create(pin, iterations: iterations);
    await store.write(key, verifier.encode());
    await _resetFailures();
  }

  Future<void> clearPin() async {
    await store.delete(key);
    await _resetFailures();
  }

  Future<void> _resetFailures() async {
    await store.delete(_failKey);
    await store.delete(_untilKey);
  }

  Future<Duration> remainingLockout([DateTime? now]) async {
    final raw = await store.read(_untilKey);
    final until = int.tryParse(raw ?? '');
    if (until == null) return Duration.zero;
    final left = until - (now ?? DateTime.now()).millisecondsSinceEpoch;
    return left <= 0 ? Duration.zero : Duration(milliseconds: left);
  }

  /// Backoff schedule: failures 1-4 free, 5th locks 30s, then doubles.
  static Duration lockoutFor(int failures) {
    if (failures < 5) return Duration.zero;
    final seconds = 30 << (failures - 5);
    return Duration(seconds: seconds > 300 ? 300 : seconds);
  }

  Future<PinCheckResult> check(String pin) async {
    final wait = await remainingLockout();
    if (wait > Duration.zero) return PinCheckResult(PinCheck.lockedOut, wait);
    final raw = await store.read(key);
    if (raw == null) return const PinCheckResult(PinCheck.notSet);

    final verifier = PinVerifier.tryDecode(raw);
    bool ok;
    if (verifier != null) {
      ok = await verifier.matches(pin);
    } else {
      // Legacy v1.0.2 pastoral PIN was stored as plain digits. Verify once,
      // then immediately replace it with a hashed verifier.
      ok = RegExp(r'^\d{4,6}$').hasMatch(raw) &&
          constantTimeEquals(utf8.encode(raw), utf8.encode(pin));
      if (ok) await setPin(pin);
    }

    if (ok) {
      await _resetFailures();
      return const PinCheckResult(PinCheck.ok);
    }
    final failures = (int.tryParse(await store.read(_failKey) ?? '') ?? 0) + 1;
    await store.write(_failKey, '$failures');
    final lock = lockoutFor(failures);
    if (lock > Duration.zero) {
      final until = DateTime.now().add(lock).millisecondsSinceEpoch;
      await store.write(_untilKey, '$until');
      return PinCheckResult(PinCheck.lockedOut, lock);
    }
    return const PinCheckResult(PinCheck.wrong);
  }
}

/// Pure lock decision, unit-tested.
bool shouldRelock({
  required bool pinEnabled,
  required DateTime? backgroundedAt,
  required DateTime now,
  Duration grace = const Duration(seconds: 60),
  bool externalFlowActive = false,
}) {
  if (!pinEnabled || externalFlowActive || backgroundedAt == null) return false;
  return now.difference(backgroundedAt) >= grace;
}

/// Tracks file-picker / share-sheet flows so returning from them never
/// triggers the app lock mid-task.
class ExternalFlow {
  ExternalFlow._();
  static int _depth = 0;
  static bool get active => _depth > 0;

  static Future<T> run<T>(Future<T> Function() action) async {
    _depth++;
    try {
      return await action();
    } finally {
      _depth--;
    }
  }
}
