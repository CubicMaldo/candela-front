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
  final FocusNode? focusNode;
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
    this.focusNode,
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
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusMedium),
      borderSide: BorderSide(color: p.red, width: 1.5),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: candelaType(size: 13, color: p.t2)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          focusNode: focusNode,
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

/// "Continuar con Google": white, per Google's branding guidelines.
class GoogleAuthButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool loading;

  const GoogleAuthButton({this.onTap, this.loading = false, super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF121110);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: (loading || onTap == null) ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: ink,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.6),
        ),
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: ink),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _GoogleMark(),
                  const SizedBox(width: 10),
                  Text(
                    'Continuar con Google',
                    style: candelaType(
                      size: 15,
                      weight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final sw = r * 0.42;
    final inner = r - sw / 2;

    void arc(Color color, double start, double sweep) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: inner),
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw
          ..strokeCap = StrokeCap.butt,
      );
    }

    arc(const Color(0xFF4285F4), -1.65, 1.72);
    arc(const Color(0xFF34A853), 0.07, 1.57);
    arc(const Color(0xFFFBBC05), 1.64, 0.78);
    arc(const Color(0xFFEA4335), 2.42, 1.05);
    canvas.drawRect(
      Rect.fromLTWH(c.dx, c.dy - sw * 0.6, r, sw * 1.2),
      Paint()..color = Colors.white,
    );
    arc(const Color(0xFF4285F4), -0.1, 0.2);
  }

  @override
  bool shouldRepaint(_GooglePainter _) => false;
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
