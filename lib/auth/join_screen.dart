import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../app/widgets.dart' show CandelaBackButton, CandelaButton;
import 'widgets.dart';

const _underageMessage = 'Debes ser mayor de 18 años para usar Candela.';

class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key});

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _usernameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  DateTime? _birthDate;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _usernameCtrl.text.trim().isNotEmpty &&
      _emailCtrl.text.trim().isNotEmpty &&
      _passwordCtrl.text.isNotEmpty &&
      _birthDate != null &&
      !_loading;

  int _ageOf(DateTime birthDate) {
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  String _formatBirthDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      builder: (ctx, child) => Theme(data: CandleTheme.dark(), child: child!),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final birthDate = _birthDate!;
    if (_ageOf(birthDate) < 18) {
      setState(() => _error = _underageMessage);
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
            birthDate: _formatBirthDate(birthDate),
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
    final birthDate = _birthDate;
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
                        focusNode: _usernameFocus,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: spacingCardGap),
                      CandelaTextField(
                        label: 'Correo electrónico',
                        hint: 'tucorreo@email.com',
                        controller: _emailCtrl,
                        focusNode: _emailFocus,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: spacingCardGap),
                      CandelaTextField(
                        label: 'Contraseña',
                        hint: 'Al menos 8 caracteres',
                        controller: _passwordCtrl,
                        focusNode: _passwordFocus,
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
                      CandelaTextField(
                        label: 'Fecha de nacimiento',
                        hint: 'AAAA-MM-DD',
                        controller: TextEditingController(
                          text: birthDate == null
                              ? ''
                              : _formatBirthDate(birthDate),
                        ),
                        readOnly: true,
                        onTap: _pickBirthDate,
                        suffixIcon: Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: CandelaPalette.night.t2,
                        ),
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
