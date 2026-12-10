import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../router/routes.dart';
import '../theme.dart';
import '../services/google_signin_service.dart';
import '../app/widgets.dart'
    show ButtonKind, CandelaButton, Wordmark, showToast;
import 'widgets.dart';
import 'google_flow_button.dart';

/// First screen for unauthenticated users, always rendered in the night palette.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AlwaysNight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    const n = CandelaPalette.night;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/city_night.png', fit: BoxFit.cover),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  n.bg.withValues(alpha: 0.25),
                  n.bg.withValues(alpha: 0.1),
                  n.bg.withValues(alpha: 0.92),
                  n.bg,
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                spacingScreen,
                0,
                spacingScreen,
                24,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Wordmark(size: 56),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      'Lo que está prendido en Barranquilla, ahora',
                      style: candelaType(
                        size: 22,
                        weight: FontWeight.w400,
                        color: n.t2,
                        height: 28 / 22,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  CandelaButton(
                    label: 'Entrar',
                    onTap: () => context.push(Routes.login),
                  ),
                  const SizedBox(height: spacingCardGap),
                  CandelaButton(
                    label: 'Crear cuenta',
                    kind: ButtonKind.secondary,
                    onTap: () => context.push(Routes.join),
                  ),
                  if (GoogleSignInService.isConfigured) ...[
                    const SizedBox(height: 20),
                    const AuthDivider(),
                    const SizedBox(height: 20),
                    Builder(
                      builder: (ctx) => GoogleFlowButton(
                        onError: (msg) => showToast(ctx, msg),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      'Solo para mayores de 18 años · Mapa © OpenStreetMap',
                      textAlign: TextAlign.center,
                      style: candelaType(
                        size: 11,
                        weight: FontWeight.w500,
                        color: n.t3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
