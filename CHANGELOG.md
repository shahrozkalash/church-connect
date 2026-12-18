# Changelog

## 1.1.0 - Portable backup, app lock, professional design (18 Dec 2026)
- **Portable password-encrypted backup (.ccbackup):** every table (members,
  families, attendance, giving, events, visitors, departments, pastoral notes,
  activity log) encrypted with AES-256-GCM; key derived from the user's backup
  password with PBKDF2-HMAC-SHA256 at 600,000 iterations, random salt and nonce
  per file, versioned envelope, header bound as authenticated data. Restores on
  any phone/install with only the password. Wrong password, tampering,
  truncation and newer-schema files fail cleanly with no data change; restore
  shows the backup date and record counts, asks for explicit confirmation, and
  applies all-or-nothing in one transaction. Forgotten password = backup cannot
  be opened; there is no recovery, and the app says so before creating one.
- **App lock:** optional 4-6 digit PIN (Settings). Asked on cold start and after
  60 seconds in the background, never mid file-picker/share-sheet. Full-screen
  keypad lock with no data behind it; back button cannot bypass. PIN stored only
  as a salted PBKDF2 verifier in secure storage. Repeated failures lock out with
  growing delays (30s doubling to 5 min), persisted across restarts. No reset:
  forgotten PIN means clearing app data and restoring the portable backup.
  A navy privacy cover hides records in the recent-apps snapshot; FLAG_SECURE is
  deliberately not set so screenshots still work.
- **Pastoral PIN:** can now be changed in Settings; stored as a salted hash
  (v1.0.2 plaintext values are verified once and upgraded automatically);
  wrong-attempt lockout now persists across restarts. Clearly labelled as
  separate from the app lock PIN.
- **Professional redesign (whole-app recomposition):** five destinations
  (Home, Members, Attendance, Giving, More); hero dashboard with today's
  snapshot, quick actions and coming-up list; grouped More hub with live counts;
  member status filters and pills; attendance progress + Present/Absent marks;
  giving totals hero; navy app bars on pushed screens; bottom-sheet forms;
  sectioned member form; reports and activity as full pages; dignified navy +
  warm gold design system. Code split from one 2,094-line file into modules
  (theme, helpers, security, backup, db, widgets, screens).
- Old same-phone (.db) backup/restore still works and is labelled as such.
- Database schema unchanged (version 2): v1.0.2 installs upgrade in place and
  keep every record.
- Tests: backup round-trip/wrong-password/tamper/truncation/no-plaintext,
  PIN hashing/change/legacy-upgrade/backoff, lock logic, lock-screen widget,
  phone-size overflow checks.

## 1.0.2 - Build-ready release
- Added the complete Android project scaffold (application id
  `com.churchconnect.manager`, app label "Church Connect", launcher icon)
  with `android:allowBackup="false"` already set, plus a GitHub Actions
  workflow that analyzes, tests and builds the release APK on Flutter 3.32.8.
- Opening/restoring a database from a newer app version now fails safely
  instead of being treated as a downgrade.
- Dashboard "Present today" counts people, not attendance rows (a member
  marked at two services was counted twice).
- Saving a member now rejects a Member ID already used by another member.
- CSV export and database backup are written to the activity log only when
  the share actually completes, not when the share sheet is dismissed.

## 1.0.1 - Review and bug-fix release

### Crashes fixed
- The **More** tab had no page behind it (7 tabs, 6 pages), so tapping it crashed the app. Visitors, departments, pastoral notes, reports, export and backup were all unreachable.
- Editing a member whose family was deleted (or had not finished loading) hit a drop-down assertion. Drop-downs now tolerate a missing value.
- Dialogs disposed their text controllers while the dialog was still animating closed ("used after being disposed"). Dialogs now own and dispose their controllers.

### Features that were not actually usable
- Pastoral notes could be viewed but never added; the add function was never wired up. There is now a pastoral screen (add, close/reopen, delete) behind the PIN gate.
- Visitors and departments could be created but never listed. Both now have list screens with delete.
- Department-member assignment (listed as "not included") is implemented: open a department and tick members.
- Members can now be deleted (with related attendance/department rows cleaned up; giving records are kept).

### Data safety
- Restore no longer risks leaving the app without a database: the current database is set aside first and put back automatically if the chosen file cannot be opened (wrong key, not a database, empty file).
- The restore file picker no longer filters on ".db" (Android has no MIME type for it, which can make the picker fail).
- The app no longer generates a new encryption key when a database file already exists without a key; it shows a clear message instead.
- Deleting a family un-links its members instead of leaving dangling family ids.
- Deleting a member keeps their giving records and remembers the donor name.
- Backup, export, restore and delete actions are now written to the activity log.

### Correctness
- Every screen now reloads after any database change (the dashboard, attendance and More counts used to go stale).
- Attendance loads in two queries instead of one per member, and shows a present/total summary.
- SQL used double-quoted string literals (`status="Active"`); now standard single quotes.
- Pastoral and activity dialogs printed a literal `\n` instead of a line break.
- Donations: amounts such as `1,000` are accepted; invalid amounts show an error instead of silently discarding the dialog; a donation linked to a member with no donor name now shows the member's name instead of a blank.
- Birthdays and anniversaries are ordered by next occurrence (with "in N days"), not January-first. Birthdays no longer disappear when there are no events. Upcoming and past events are separated.
- Member form: dates are validated (YYYY-MM-DD, real calendar dates) and have a date picker; email is validated; blank optional fields are stored as empty rather than as empty strings.
- Pastoral PIN: exactly 6 digits with confirmation, "incorrect PIN" feedback, a Cancel button, and a 1-minute lock-out after 5 wrong attempts (in memory only).
- CSV export: UTF-8 byte-order mark so Excel shows non-English names correctly; cells that start with `=`, `@` etc. are neutralised against spreadsheet formula injection.
- Layout: the 3-column stat cards on the More tab no longer overflow; the 7-item bottom bar shows only the selected label.

### Build
- `pubspec.yaml`: requires Flutter 3.27+ / Dart 3.6+ (the theme uses `CardThemeData`); `intl` constraint widened.
- Drop-downs use `DropdownButton` so they do not depend on the `DropdownButtonFormField.value` API that newer Flutter versions deprecate.
- Added unit tests for date handling, money formatting and CSV safety.

## Expanded offline release
- Added visitor register.
- Added department/ministries directory.
- Added PIN-gated pastoral notes.
- Added basic activity history for selected record creation actions.
- Added summary reports, birthday and membership-anniversary lists.
- Added member CSV export.
- Added encrypted database backup and same-installation restore.
- Added database schema migration to version 2.
