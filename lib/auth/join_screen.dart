import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../app/widgets.dart' show CandelaBackButton, CandelaButton;
import 'widgets.dart';

class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key});

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  DateTime? _birthDate;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _usernameCtrl.text.trim().isNotEmpty &&
      _emailCtrl.text.trim().isNotEmpty &&
      _passwordCtrl.text.isNotEmpty &&
      _birthDate != null &&
      !_loading;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final birthDate = _birthDate!;
    if (!isAdult(birthDate)) {
      setState(() => _error = underageMessage);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(authApiProvider)
          .register(
            email: _emailCtrl.text.trim(),
            username: _usernameCtrl.text.trim(),
            password: _passwordCtrl.text,
            birthDate: formatBirthDate(birthDate),
          );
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
              const SizedBox(height: 28),
              Text(
                'Crea tu cuenta',
                style: displayType(CandelaPalette.night.t1),
              ),
              const SizedBox(height: 6),
              Text(
                'Toma menos de un minuto.',
                style: candelaType(size: 15, color: CandelaPalette.night.t2),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CandelaTextField(
                        label: 'Nombre de usuario',
                        hint: 'tu_usuario',
                        controller: _usernameCtrl,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: spacingCardGap),
                      CandelaTextField(
                        label: 'Correo electrónico',
                        hint: 'tucorreo@email.com',
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: spacingCardGap),
                      CandelaTextField(
                        label: 'Contraseña',
                        hint: 'Al menos 8 caracteres',
                        controller: _passwordCtrl,
                        obscureText: _obscure,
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
                      const SizedBox(height: spacingCardGap),
                      BirthDateField(
                        value: _birthDate,
                        onChanged: (d) => setState(() => _birthDate = d),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        CandelaErrorBanner(_error!),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: spacingCardGap),
              ListenableBuilder(
                listenable: Listenable.merge([
                  _usernameCtrl,
                  _emailCtrl,
                  _passwordCtrl,
                ]),
                builder: (ctx, _) => CandelaButton(
                  label: 'Crear mi cuenta',
                  loading: _loading,
                  onTap: _canSubmit ? _submit : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
