import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../app/widgets.dart' show CandelaBackButton, CandelaButton;
import 'widgets.dart';

const _underageMessage = 'Debes ser mayor de 18 años para usar Candela.';

/// Final step of the Google sign-up: the email is already verified by Google,
/// so only the username and birth date (18+) remain.
class GoogleCompleteScreen extends ConsumerStatefulWidget {
  final String idToken;
  final String email;

  const GoogleCompleteScreen({
    required this.idToken,
    required this.email,
    super.key,
  });

  @override
  ConsumerState<GoogleCompleteScreen> createState() =>
      _GoogleCompleteScreenState();
}

class _GoogleCompleteScreenState extends ConsumerState<GoogleCompleteScreen> {
  final _usernameCtrl = TextEditingController();
  final _usernameFocus = FocusNode();

  DateTime? _birthDate;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _usernameCtrl.text.trim().isNotEmpty && _birthDate != null && !_loading;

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
          .registerWithGoogle(
            idToken: widget.idToken,
            username: _usernameCtrl.text.trim(),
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
                'Ya casi estás',
                style: displayType(CandelaPalette.night.t1),
              ),
              const SizedBox(height: 6),
              Text(
                'Tu cuenta de Google está lista. Completa tu perfil.',
                style: candelaType(size: 15, color: CandelaPalette.night.t2),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: CandelaPalette.night.s1,
                          borderRadius: BorderRadius.circular(radiusMedium),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.mail_outline_rounded,
                              size: 18,
                              color: CandelaPalette.night.t2,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.email,
                                overflow: TextOverflow.ellipsis,
                                style: candelaType(
                                  size: 15,
                                  weight: FontWeight.w500,
                                  color: CandelaPalette.night.t1,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: CandelaPalette.night.sage,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: spacingCardGap),
                      CandelaTextField(
                        label: 'Nombre de usuario',
                        hint: 'tu_usuario',
                        controller: _usernameCtrl,
                        focusNode: _usernameFocus,
                        keyboardType: TextInputType.text,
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
                listenable: _usernameCtrl,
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
