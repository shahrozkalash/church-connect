part of '../main.dart';

// ---------------------------------------------------------------------------
// Formatting / date helpers (unchanged behaviour from v1.0.2)
// ---------------------------------------------------------------------------

const kAppVersion = '1.1.0';
const kSchemaVersion = 2;

/// Strict yyyy-MM-dd parser. Returns null for anything else (including 2023-02-30).
DateTime? parseIsoDate(String? value) {
  if (value == null) return null;
  final v = value.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) return null;
  final d = DateTime.tryParse(v);
  if (d == null) return null;
  return DateFormat('yyyy-MM-dd').format(d) == v ? d : null;
}

String dateLabel(String? value) {
  if (value == null || value.isEmpty) return 'Not set';
  final d = parseIsoDate(value);
  return d == null ? value : DateFormat('d MMM yyyy').format(d);
}

String today() => DateFormat('yyyy-MM-dd').format(DateTime.now());

String money(Object? value, [String currency = 'PKR']) =>
    '$currency ${NumberFormat('#,##0.##').format((value as num?) ?? 0)}';

bool hasText(Object? v) => v != null && v.toString().trim().isNotEmpty;

String? textOrNull(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

String? optionalDateError(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  return parseIsoDate(t) == null ? 'Use YYYY-MM-DD' : null;
}

/// Days from [now] until the next yearly occurrence of the month/day in [iso].
int? daysUntilNext(String? iso, [DateTime? now]) {
  final d = parseIsoDate(iso);
  if (d == null) return null;
  final n = now ?? DateTime.now();
  final t = DateTime.utc(n.year, n.month, n.day);
  var next = DateTime.utc(t.year, d.month, d.day);
  if (next.isBefore(t)) next = DateTime.utc(t.year + 1, d.month, d.day);
  return next.difference(t).inDays;
}

/// Rows with a valid date in [key], soonest yearly occurrence first, each with a '_days' value.
List<Map<String, Object?>> upcomingByDate(
    List<Map<String, Object?>> rows, String key) {
  final out = <MapEntry<int, Map<String, Object?>>>[];
  for (final r in rows) {
    final days = daysUntilNext(r[key]?.toString());
    if (days != null) out.add(MapEntry(days, r));
  }
  out.sort((a, b) => a.key.compareTo(b.key));
  return out.map((e) => <String, Object?>{...e.value, '_days': e.key}).toList();
}

String daysLabel(Object? days) {
  if (days is! int) return '';
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  return 'in $days days';
}

/// Guards CSV cells against spreadsheet formula injection.
String csvSafe(Object? v) {
  final s = (v ?? '').toString();
  if (s.isEmpty) return s;
  final first = s[0];
  if (first == '=' || first == '@' || first == '\t' || first == '\r')
    return "'$s";
  if ((first == '+' || first == '-') && RegExp(r'[A-Za-z]').hasMatch(s))
    return "'$s";
  return s;
}

void showSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<String?> pickIsoDate(BuildContext context, String current) async {
  final first = DateTime(1900);
  final last = DateTime(2100);
  var initial = parseIsoDate(current) ?? DateTime.now();
  if (initial.isBefore(first) || initial.isAfter(last))
    initial = DateTime.now();
  final d = await showDatePicker(
      context: context, initialDate: initial, firstDate: first, lastDate: last);
  return d == null ? null : DateFormat('yyyy-MM-dd').format(d);
}

String initialsOf(String first, String last) {
  final a = first.trim().isEmpty ? '' : first.trim()[0];
  final b = last.trim().isEmpty ? '' : last.trim()[0];
  final s = (a + b).toUpperCase();
  return s.isEmpty ? '?' : s;
}
