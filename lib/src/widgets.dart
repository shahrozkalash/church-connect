part of '../main.dart';

// ---------------------------------------------------------------------------
// Shared design widgets (v1.1.0)
// ---------------------------------------------------------------------------

/// Loads data and reloads it automatically after any database write.
class DbBuilder<T> extends StatelessWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  const DbBuilder({super.key, required this.load, required this.builder});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: DB.instance.changes,
        builder: (context, _, __) => FutureBuilder<T>(
          future: load(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load data.\n${snap.error}',
                      textAlign: TextAlign.center),
                ),
              );
            }
            if (!snap.hasData)
              return const Center(
                  child: CircularProgressIndicator(color: CC.navy));
            return builder(context, snap.data as T);
          },
        ),
      );
}

/// Drop-down that never asserts when the current value is missing from [items].
class PickerField<T> extends StatelessWidget {
  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  const PickerField(
      {super.key,
      required this.label,
      required this.value,
      required this.items,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final valid = items.any((i) => i.value == value);
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
            isExpanded: true,
            value: valid ? value : null,
            items: items,
            onChanged: onChanged),
      ),
    );
  }
}

/// Eyebrow + title + subtitle header used at the top of every tab screen.
class PageHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? action;
  const PageHeader(
      {super.key,
      required this.eyebrow,
      required this.title,
      this.subtitle,
      this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(eyebrow.toUpperCase(),
                  style: const TextStyle(
                      color: CC.goldDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6)),
              const SizedBox(height: 4),
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ]),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ]),
      );
}

class SectionHeading extends StatelessWidget {
  final String text;
  final String? trailing;
  const SectionHeading(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(children: [
          Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                  color: CC.gold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 9),
          Expanded(
              child:
                  Text(text, style: Theme.of(context).textTheme.titleMedium)),
          if (trailing != null)
            Text(trailing!, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );
}

class IconSquare extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;
  const IconSquare(this.icon,
      {super.key,
      this.background = CC.goldTint,
      this.foreground = CC.navy,
      this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: foreground, size: size * 0.52),
      );
}

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
  const StatTile(
      {super.key,
      required this.label,
      required this.value,
      required this.icon,
      this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(children: [
              IconSquare(icon, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: CC.ink)),
                    ),
                    Text(label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );
}

class MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;
  const MenuTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.badge});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: IconSquare(icon),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: CC.goldTint,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(badge!,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: CC.navy)),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: CC.muted),
          ]),
          onTap: onTap,
        ),
      );
}

class StatusPill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  const StatusPill(this.text,
      {super.key, this.background = CC.goldTint, this.foreground = CC.navy});

  factory StatusPill.forStatus(String status) {
    switch (status) {
      case 'Active':
        return const StatusPill('Active',
            background: Color(0xFFE2F1E7), foreground: CC.success);
      case 'Visitor':
        return const StatusPill('Visitor');
      default:
        return StatusPill(status,
            background: const Color(0xFFECEFF3), foreground: CC.muted);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(999)),
        child: Text(text,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: foreground)),
      );
}

class InitialsAvatar extends StatelessWidget {
  final String initials;
  final double radius;
  const InitialsAvatar(this.initials, {super.key, this.radius = 23});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: CC.navy,
        child: Text(initials,
            style: TextStyle(
                color: CC.gold,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.62)),
      );
}

class EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState(this.title, this.subtitle, this.icon,
      {super.key, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                  color: CC.goldTint, shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: CC.navy),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.add),
                  label: Text(actionLabel!)),
            ],
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Form sheets
// ---------------------------------------------------------------------------

class FieldSpec {
  final String label;
  final bool required;
  final int lines;
  final TextInputType? type;
  final bool obscure;
  final bool isDate;
  final String initial;
  final String? helper;
  final List<TextInputFormatter>? formatters;
  final String? Function(String)? validator;
  const FieldSpec(this.label,
      {this.required = false,
      this.lines = 1,
      this.type,
      this.obscure = false,
      this.isDate = false,
      this.initial = '',
      this.helper,
      this.formatters,
      this.validator});
}

/// A bottom-sheet form that owns (and safely disposes) its controllers.
/// Obscure fields get a show/hide eye.
class FieldsSheet extends StatefulWidget {
  final String title;
  final String? intro;
  final List<FieldSpec> fields;
  final String saveLabel;
  const FieldsSheet(
      {super.key,
      required this.title,
      this.intro,
      required this.fields,
      this.saveLabel = 'Save'});
  @override
  State<FieldsSheet> createState() => _FieldsSheetState();
}

class _FieldsSheetState extends State<FieldsSheet> {
  final formKey = GlobalKey<FormState>();
  late final List<TextEditingController> ctrls =
      widget.fields.map((f) => TextEditingController(text: f.initial)).toList();
  late final List<bool> hidden = widget.fields.map((f) => f.obscure).toList();

  @override
  void dispose() {
    for (final c in ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> pick(int i) async {
    final v = await pickIsoDate(context, ctrls[i].text);
    if (v != null) ctrls[i].text = v;
  }

  void submit() {
    if (!formKey.currentState!.validate()) return;
    Navigator.pop(context, ctrls.map((c) => c.text.trim()).toList());
  }

  Widget fieldAt(int i) {
    final f = widget.fields[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrls[i],
        maxLines: f.obscure ? 1 : f.lines,
        keyboardType: f.type,
        obscureText: hidden[i],
        inputFormatters: f.formatters,
        decoration: InputDecoration(
          labelText: f.isDate ? '${f.label} (YYYY-MM-DD)' : f.label,
          helperText: f.helper,
          helperMaxLines: 3,
          suffixIcon: f.isDate
              ? IconButton(
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () => pick(i))
              : f.obscure
                  ? IconButton(
                      icon: Icon(hidden[i]
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => hidden[i] = !hidden[i]),
                    )
                  : null,
        ),
        validator: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return f.required ? 'Required' : null;
          if (f.isDate && parseIsoDate(t) == null) return 'Use YYYY-MM-DD';
          return f.validator?.call(t);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
          child: Form(
            key: formKey,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                          color: CC.border,
                          borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(widget.title,
                      style: Theme.of(context).textTheme.titleLarge),
                  if (widget.intro != null) ...[
                    const SizedBox(height: 6),
                    Text(widget.intro!,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                  const SizedBox(height: 16),
                  for (var i = 0; i < widget.fields.length; i++) fieldAt(i),
                  const SizedBox(height: 6),
                  FilledButton(
                      onPressed: submit, child: Text(widget.saveLabel)),
                  const SizedBox(height: 8),
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                ]),
          ),
        ),
      ),
    );
  }
}

Future<List<String>?> askFields(
        BuildContext context, String title, List<FieldSpec> fields,
        {String saveLabel = 'Save', String? intro}) =>
    showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FieldsSheet(
          title: title, intro: intro, fields: fields, saveLabel: saveLabel),
    );

Future<bool> confirmAction(BuildContext context,
    {required String title,
    required String message,
    String confirmLabel = 'Confirm',
    bool destructive = false}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: CC.danger)
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return yes == true;
}

Future<void> confirmDelete(BuildContext context, Future<void> Function() action,
    {String title = 'Delete record?',
    String message = 'This action cannot be undone.'}) async {
  if (await confirmAction(context,
      title: title,
      message: message,
      confirmLabel: 'Delete',
      destructive: true)) {
    await action();
  }
}

/// Full-screen busy overlay for slow crypto (PBKDF2) work.
Future<T> withBusy<T>(
    BuildContext context, String message, Future<T> Function() action) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      content: Row(children: [
        const CircularProgressIndicator(color: CC.navy),
        const SizedBox(width: 18),
        Expanded(child: Text(message)),
      ]),
    ),
  );
  try {
    return await action();
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}
