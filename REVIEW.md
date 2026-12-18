# Church Connect — v1.1.0 round notes (18 Dec 2026)

Built on Sheroz's instruction: portable backup + app lock + professional design.

## Portable backup security model
- AES-256-GCM authenticated encryption (`cryptography` package, no hand-rolled
  cipher/KDF), PBKDF2-HMAC-SHA256 at 600,000 iterations (OWASP grade), random
  16-byte salt + 12-byte nonce per file, versioned JSON envelope, header bound
  as GCM additional authenticated data.
- Payload: all 10 tables including pastoral notes and activity log, schema and
  app version, creation timestamp. Column whitelist + type validation on
  restore; unknown columns ignored; newer schema refused.
- Restore: password first, full decrypt+validate, then a confirmation showing
  backup date and per-table counts, then one transaction (all-or-nothing).
  Wrong password / tamper / truncation change nothing.
- Red-team tests: exported bytes contain no member names, phone, family name or
  pastoral text; bit-flip in ciphertext and header tamper both fail the tag;
  two exports of identical data differ.
- Legacy .db backup/restore kept, clearly labelled same-phone-only.

## App lock / PINs
- Optional app PIN (4-6 digits): cold start + 60s background grace, suppressed
  during file-picker/share flows, full-screen keypad, back cannot bypass,
  privacy cover for the recents snapshot, FLAG_SECURE deliberately off so
  screenshots still work.
- PINs stored only as salted PBKDF2 verifiers (120,000 iterations) in secure
  storage. Backoff after 5 failures: 30s doubling to 5 min, persisted.
- Pastoral PIN: changeable in Settings; v1.0.2 plaintext value verified once
  then replaced by a hash; lockout persists across restarts.
- No reset/backdoor anywhere. Forgotten app PIN = clear data + restore backup.

## Design
Whole-app recomposition (not a recolour): 5-tab shell, hero dashboard with
today snapshot, grouped More hub, bottom-sheet forms, sectioned member form,
attendance progress + segmented marks, giving hero, reports/activity pages,
navy + warm gold system. Preview: ../design-preview/index.html.

## Remaining limits
- Add/delete only for most record types (members have edit) — unchanged.
- No staff accounts/roles, no biometrics, giving amounts still floating point,
  events have no time/recurrence, CSV export is unencrypted, release APK is
  debug-signed (Play Store needs a real keystore kept permanently).
- Not yet tested on Sheroz's Oppo at time of writing.

---

# Church Connect — code review (11 Dec 2026)

Reviewed: the uploaded `church_member_manager_flutter_source_fixed` archive
(single-file Flutter app, `lib/main.dart`, ~2,070 lines, version 1.0.1).

## What the app does
Offline church administration: members (add/edit/search/delete, family link,
status), families, attendance by service/date, giving records with
currency-separated totals, events + upcoming birthdays, visitor register,
departments/ministries with member assignment, PIN-gated pastoral notes,
reports, activity log, CSV member export, encrypted database backup/restore.
Data lives in a SQLCipher-encrypted local database; the key is held in
Android Keystore / iOS Keychain via flutter_secure_storage. No network,
accounts, ads or analytics.

## Verdict
Solid, careful code for its size — the 1.0.1 fix pass (More-tab crash,
dialog controller disposal, restore safety, CSV formula-injection guard,
date handling) is real and well judged. It was **not compilable as uploaded**
because the archive contained no `android/` (or `ios/`) project scaffold.
That scaffold is now included, with the manifest's `allowBackup="false"`
already set, a launcher icon, and a CI workflow that analyzes, tests and
builds the APK.

## Fixes applied in 1.0.2
1. Restoring/opening a database created by a **newer** app version now fails
   with a clear message instead of going through a downgrade path.
2. Dashboard "Present today" counted attendance *rows* — a member marked at
   two services counted twice. Now counts distinct members.
3. Duplicate Member IDs are rejected on save (previously allowed silently).
4. Export/backup are logged in the activity log only when the share
   completes, not when the share sheet is dismissed.

## Important limitations to know before real records go in
1. **Backup portability (biggest risk).** A backup is a copy of the encrypted
   database and can only be opened with the key in the original
   installation's secure storage. If the phone is lost, the app is
   uninstalled, or app data is cleared, the backup file alone cannot recover
   the records. A password-protected export (key derived from a passphrase
   the church keeps) is the proper fix and should come before this holds the
   only copy of real records.
2. **No app lock or staff roles.** Anyone holding the unlocked phone can see
   members and giving. Only pastoral notes have a PIN; the PIN cannot be
   changed or reset in-app (forgotten PIN = pastoral notes locked), and the
   wrong-attempt lock-out resets when the app restarts.
3. **Add/delete only** for families, events, donations, visitors,
   departments and pastoral notes — a typo means delete and re-add. Only
   members have an edit form.
4. Attendance covers Active members only, with a fixed service list (no
   custom service names) and no attendance history/report export.
5. Giving amounts are stored as floating point; fine at church scale, but a
   finance-grade version would store minor units (paisa/cents) as integers.
6. Events have a date but no time and no recurrence; birthday/anniversary
   reminders are in-app lists, not phone notifications.
7. CSV export is unencrypted personal data — share it only through approved
   channels.
8. Release APK is debug-signed for direct installation. A Play Store release
   needs a real keystore, and the signing key must then stay the same for
   in-place updates.
9. Everything is in one 2,000+ line file and tests cover only the date/money/
   CSV helpers — fine for now, worth splitting before it grows.

## Suggested next round (in order)
1. Password-encrypted backup/export that restores on a new phone.
2. App PIN/biometric lock + change/reset pastoral PIN.
3. Edit forms for donations, events, families, visitors, departments.
4. Attendance report (per-service history, monthly summary, export).
5. Event times + local notifications for birthdays/anniversaries/events.
