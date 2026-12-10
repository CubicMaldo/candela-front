import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../services/auth_service.dart';
import '../services/google_signin_service.dart';
import '../theme.dart';

/// Self-contained "Continuar con Google" flow: native sign-in → ID token →
/// POST /api/auth/google → signed in, or the complete-profile screen when the
/// email has no Candela account yet. Renders nothing while the Google Cloud
/// client ID is not configured (see config.dart).
class GoogleFlowButton extends ConsumerStatefulWidget {
  /// Called with a user-facing message when the flow fails. Cancelling the
  /// account picker is not a failure.
  final ValueChanged<String> onError;

  const GoogleFlowButton({required this.onError, super.key});

  @override
  ConsumerState<GoogleFlowButton> createState() => _GoogleFlowButtonState();
}

class _GoogleFlowButtonState extends ConsumerState<GoogleFlowButton> {
  bool _loading = false;

  Future<void> _signIn() async {
    setState(() => _loading = true);
    try {
      final idToken = await GoogleSignInService.obtainIdToken();
      if (idToken == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final outcome = await ref
          .read(authApiProvider)
          .loginWithGoogle(idToken: idToken);
      if (!mounted) return;

      if (outcome.needsRegistration) {
        setState(() => _loading = false);
        context.push(
          Routes.googleComplete,
          extra: GoogleCompleteArgs(
            idToken: idToken,
            email: outcome.pendingEmail!,
          ),
        );
        return;
      }

      await ref.read(authProvider.notifier).setAuthenticated(outcome.auth!);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      widget.onError(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      widget.onError('No pudimos conectar con Google. Inténtalo de nuevo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!GoogleSignInService.isConfigured) return const SizedBox.shrink();
    const ink = Color(0xFF121110);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _loading ? null : _signIn,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: ink,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.6),
        ),
        child: _loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: ink),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CustomPaint(painter: _GooglePainter()),
                  ),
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
