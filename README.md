# Church Connect — Flutter source project

An offline-first church administration app for Android and iOS.

## Included features
- Member directory: add, edit, search, member ID, contact details, birth date, joining date, status and family link.
- Family records and household grouping.
- Attendance marking by member, date and service/meeting.
- Donation records with donor, optional member link, category, date, notes and currency.
- Currency-separated donation summaries (no currency conversion).
- Church events.
- Birthday list and membership-anniversary lists in reports.
- Visitor register (list, add, delete) with visit date and follow-up notes.
- Department/ministries directory with member assignment.
- PIN-gated pastoral notes (add, close/reopen, delete).
- Activity log for record creation/deletion, export, backup and restore.
- Summary reports for members, active members, families, visitors, attendance and giving.
- CSV export of the member directory.
- Portable password-encrypted backup (.ccbackup) that restores on any phone, plus legacy same-installation database backup.
- Optional app lock PIN; pastoral PIN with in-app change.
- Local database encryption key held in Android Keystore / iOS Keychain via flutter_secure_storage.
- No cloud sync, analytics, ads or network requests.

## v1.1.0: portable backup, app lock, professional design
- **Portable backup (recommended):** Settings → Create portable backup. Set a
  backup password (8+ characters); the `.ccbackup` file contains every record,
  encrypted with AES-256-GCM using a key derived from that password
  (PBKDF2-HMAC-SHA256, 600,000 iterations). It restores on any phone with
  Church Connect — only the password is needed. **If the password is forgotten
  the backup cannot be opened; there is no recovery.** Keep file and password
  safe, in separate places.
- **App lock:** Settings → Turn on app lock. Optional 4-6 digit PIN asked when
  the app opens and after a minute in the background. No reset exists.
- **Pastoral PIN** (separate from the app PIN) protects confidential notes and
  can be changed in Settings.
- The old `.db` backup still exists but only opens on the same
  phone/installation; it is labelled "Old-style backup" in Settings.

## Requirements
- Flutter 3.27 or newer (Dart 3.6+)
- Android Studio and Android SDK for Android builds.
- Xcode on macOS for iOS builds. iOS builds cannot be produced on Windows.

## Run
The Android project scaffold is included (`android/`, application id
`com.churchconnect.manager`, minimum Android 8.0), and
`android:allowBackup="false"` is already set in the manifest — this matters:
Android Auto Backup must never restore the encrypted database file after a
reinstall *without* its key (which lives in the Keystore), or the app could
no longer open it. For iOS, run `flutter create --platforms=ios .` on a Mac.

```bash
flutter pub get
flutter run
```

A GitHub Actions workflow (`.github/workflows/build-apk.yml`) analyzes,
tests and builds the release APK on every push (Flutter 3.32.8, Java 17).
The release APK is signed with the debug key so it installs directly; create
a real upload keystore before any Play Store release.

Build Android APK:

```bash
flutter build apk --release
```

APK output: `build/app/outputs/flutter-apk/app-release.apk`.

Build iOS on a Mac:

```bash
flutter build ios --release
```

Then configure signing and archive using Xcode.

## Important security and implementation limitations
Releases are compiled, analyzed and tested by GitHub Actions (Flutter 3.32.8). The release APK is debug-signed for direct installation; create a real upload keystore before any Play Store release, and keep that signing key forever after. Test on the actual phone before relying on it for the only copy of real records.

The SQLCipher database is encrypted at rest; its key lives in device secure storage. The portable backup is the device-independent copy: it is encrypted with a key derived from the backup password, so the file plus password restore everything on a new phone. The old .db backup still only opens where the original key exists. Any restore that fails leaves current records untouched.

App lock and pastoral PINs are stored only as salted PBKDF2 hashes in secure storage, with persisted wrong-attempt lockouts. They are UI gates, not per-staff identity or role-based access control; there are still no named staff accounts or Admin/Pastor/Secretary/Finance roles, and no biometric unlock. The activity log records creation/deletion, member edits, and export/backup/restore, but not every field-level change.

Notifications are not yet scheduled as operating-system push/local notifications. Birthday and membership-anniversary dates are listed (soonest first) on the Events tab and in reports for staff review.

Donation information and pastoral notes are sensitive. Restrict physical device access, use a strong device passcode, keep encrypted backups in a controlled location, and follow applicable privacy, safeguarding, consent and record-retention rules. Do not store bank passwords, card numbers or payment credentials.
