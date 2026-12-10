import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

/// Access screens always sit at night, whatever the system theme.
class AlwaysNight extends StatelessWidget {
  final Widget child;
  const AlwaysNight({required this.child, super.key});

  static final _theme = CandleTheme.dark();

  static const _overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: _overlay,
    child: Theme(data: _theme, child: child),
  );
}

/// Labelled text field: meta label above a 52 px box. The border goes grey on
/// focus and red when [error] is set.
class CandelaTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType keyboardType;
  final Widget? suffixIcon;
  final bool readOnly;
  final bool error;
  final VoidCallback? onTap;

  const CandelaTextField({
    required this.label,
    this.hint,
    required this.controller,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.suffixIcon,
    this.readOnly = false,
    this.error = false,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final errorBorder = Theme.of(context).inputDecorationTheme.errorBorder;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: candelaType(size: 13, color: p.t2)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          readOnly: readOnly,
          onTap: onTap,
          style: candelaType(size: 16, color: p.t1),
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffixIcon,
            suffixIconColor: p.t2,
            enabledBorder: error ? errorBorder : null,
            focusedBorder: error ? errorBorder : null,
          ),
        ),
      ],
    );
  }
}

const underageMessage = 'Debes ser mayor de 18 años para usar Candela.';

int ageOf(DateTime birthDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var age = today.year - birthDate.year;
  if (today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day)) {
    age--;
  }
  return age;
}

bool isAdult(DateTime birthDate, {DateTime? now}) =>
    ageOf(birthDate, now: now) >= 18;

String formatBirthDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Read-only birth-date picker field shared by the two registration screens.
class BirthDateField extends StatefulWidget {
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;

  const BirthDateField({
    required this.value,
    required this.onChanged,
    super.key,
  });

  @override
  State<BirthDateField> createState() => _BirthDateFieldState();
}

class _BirthDateFieldState extends State<BirthDateField> {
  final _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _syncText();
  }

  @override
  void didUpdateWidget(covariant BirthDateField old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) _syncText();
  }

  void _syncText() {
    _ctrl.text = widget.value == null ? '' : formatBirthDate(widget.value!);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.value ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      builder: (ctx, child) => Theme(data: CandleTheme.dark(), child: child!),
    );
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => CandelaTextField(
    label: 'Fecha de nacimiento',
    hint: 'AAAA-MM-DD',
    controller: _ctrl,
    readOnly: true,
    onTap: _pick,
    suffixIcon: Icon(
      Icons.calendar_today_outlined,
      size: 18,
      color: CandelaPalette.night.t2,
    ),
  );
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('o', style: candelaType(size: 13, color: p.t2)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Inline error line: alert icon + message in the danger colour.
class CandelaErrorBanner extends StatelessWidget {
  final String message;
  const CandelaErrorBanner(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Icons.error_outline_rounded, color: p.red, size: 16),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(message, style: candelaType(size: 13, color: p.red)),
        ),
      ],
    );
  }
}
