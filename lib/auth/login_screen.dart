import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../router/routes.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../services/google_signin_service.dart';
import '../app/widgets.dart' show ButtonKind, CandelaBackButton, CandelaButton;
import 'google_flow_button.dart';
import 'widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _emailCtrl.text.trim().isNotEmpty &&
      _passwordCtrl.text.isNotEmpty &&
      !_loading;

  Future<void> _login() async {
    if (!_canSubmit) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(authApiProvider)
          .login(email: _emailCtrl.text.trim(), password: _passwordCtrl.text);
      await ref.read(authProvider.notifier).setAuthenticated(result);
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = 'Algo salió mal. Inténtalo de nuevo.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      AlwaysNight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            spacingScreen,
            8,
            spacingScreen,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CandelaBackButton(),
              const SizedBox(height: 32),
              Text('Entrar', style: displayType(CandelaPalette.night.t1)),
              const SizedBox(height: 8),
              Text(
                'Vuelve a lo que está prendido',
                style: candelaType(size: 15, color: CandelaPalette.night.t2),
              ),
              const SizedBox(height: 32),
              CandelaTextField(
                label: 'Correo',
                hint: 'tucorreo@email.com',
                controller: _emailCtrl,
                focusNode: _emailFocus,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              CandelaTextField(
                label: 'Contraseña',
                hint: 'Tu contraseña',
                controller: _passwordCtrl,
                focusNode: _passwordFocus,
                obscureText: _obscure,
                error: _error != null,
                keyboardType: TextInputType.visiblePassword,
                suffixIcon: GestureDetector(
                  onTap: () => setState(() => _obscure = !_obscure),
                  child: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: CandelaPalette.night.t2,
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                CandelaErrorBanner(_error!),
              ],
              const Spacer(),
              ListenableBuilder(
                listenable: Listenable.merge([_emailCtrl, _passwordCtrl]),
                builder: (ctx, _) => CandelaButton(
                  label: 'Entrar',
                  loading: _loading,
                  onTap: _canSubmit ? _login : null,
                ),
              ),
              const SizedBox(height: spacingCardGap),
              Center(
                child: CandelaButton(
                  label: 'Crear una cuenta',
                  kind: ButtonKind.quiet,
                  height: 44,
                  expand: false,
                  onTap: () => context.push(Routes.join),
                ),
              ),
              if (GoogleSignInService.isConfigured) ...[
                const SizedBox(height: 16),
                const AuthDivider(),
                const SizedBox(height: 16),
                GoogleFlowButton(
                  onError: (msg) => setState(() => _error = msg),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
