import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../services/auth_service.dart';
import '../services/google_signin_service.dart';
import 'widgets.dart';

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
    return GoogleAuthButton(loading: _loading, onTap: _signIn);
  }
}
