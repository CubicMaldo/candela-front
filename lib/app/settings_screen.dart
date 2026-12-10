import '../providers/network_providers.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart' show ApiException;
import '../providers/profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/theme_provider.dart';
import 'widgets.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  PrivacyMode? _privacy;
  bool? _rankingOptIn;
  bool _busy = false;

  static const _privacyLabels = {
    PrivacyMode.public: 'Público',
    PrivacyMode.friends: 'Amigos',
    PrivacyMode.private: 'Privado',
  };

  static const _privacyHints = {
    PrivacyMode.public: 'Cualquier persona puede ver tu perfil completo',
    PrivacyMode.friends: 'Solo tus amigos ven tu perfil completo',
    PrivacyMode.private: 'Nadie te encuentra si no es tu amigo',
  };

  static const _themeLabels = {
    ThemeMode.system: 'Sistema',
    ThemeMode.light: 'Claro',
    ThemeMode.dark: 'Oscuro',
  };

  Future<void> _setPrivacy(PrivacyMode mode, PrivacyMode current) async {
    if (mode == current || _busy) return;
    final previous = _privacy;
    final invalidate = ProviderScope.containerOf(
      context,
      listen: false,
    ).invalidate;
    setState(() {
      _privacy = mode;
      _busy = true;
    });
    try {
      await ref.read(usersApiProvider).updatePrivacy(mode);
      invalidate(myProfileProvider);
      if (mounted) {
        showToast(context, 'Privacidad actualizada a ${_privacyLabels[mode]}');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _privacy = previous);
      showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRankingOptIn(bool value) async {
    if (_busy) return;
    final previous = _rankingOptIn;
    final invalidate = ProviderScope.containerOf(
      context,
      listen: false,
    ).invalidate;
    setState(() {
      _rankingOptIn = value;
      _busy = true;
    });
    try {
      final result = await ref.read(usersApiProvider).updateRankingOptIn(value);
      invalidate(myProfileProvider);
      if (mounted) setState(() => _rankingOptIn = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _rankingOptIn = previous);
      showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres cerrar tu sesión en este dispositivo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(authProvider.notifier).signOut();
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: const Text('Eliminar cuenta'),
        content: const Text(
          'Esta acción es permanente. Se eliminarán tu perfil, tus fotos, tus '
          'check-ins, tus planes y tus puntos. No se puede deshacer. '
          '¿Quieres continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.palette.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(authApiProvider).deleteAccount();
      await ref.read(authProvider.notifier).signOut();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  List<Widget> _profileSections(
    User profile,
    Widget Function(String) label,
    Widget Function(Widget) padded,
  ) {
    final p = context.palette;
    final protected = profile.isProtected || profile.age < 18;
    final privacy = _privacy ?? profile.privacyMode;
    final rankingOptIn = _rankingOptIn ?? profile.rankingOptIn;
    return [
      label('Quién ve tu perfil'),
      Panel(
        children: [
          padded(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Segmented<PrivacyMode>(
                  options: [
                    for (final m
                        in protected
                            ? const [PrivacyMode.friends, PrivacyMode.private]
                            : PrivacyMode.values)
                      (m, _privacyLabels[m]!),
                  ],
                  selected: privacy,
                  onChanged: (m) => _setPrivacy(m, privacy),
                ),
                const SizedBox(height: 10),
                if (protected)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Modo protegido: tu cuenta no puede ser pública',
                      style: candelaType(
                        size: 13,
                        weight: FontWeight.w500,
                        color: p.t1,
                      ),
                    ),
                  ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    _privacyHints[privacy]!,
                    key: ValueKey(privacy),
                    style: candelaType(size: 13, color: p.t2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      label('Privacidad'),
      Panel(
        children: [
          _ToggleRow(
            title: 'Participar en rankings',
            subtitle: 'Comparte tu posición con tus amigos',
            value: rankingOptIn,
            onChanged: _setRankingOptIn,
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final profile = ref.watch(myProfileProvider).value;
    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(t, style: candelaType(size: 13, color: p.t2)),
    );
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: child,
    );
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            spacingScreen,
            8,
            spacingScreen,
            30,
          ),
          children: [
            const ScreenHeader(title: 'Ajustes', showBack: true, padded: false),
            const SizedBox(height: 28),
            if (profile != null)
              ..._profileSections(profile, label, padded)
            else
              AsyncView<User>(
                future: ref.watch(myProfileProvider.future),
                errorTitle: 'No se pudo cargar tu perfil',
                onRetry: () => ref.invalidate(myProfileProvider),
                builder: (_) => const SizedBox.shrink(),
              ),
            const SizedBox(height: 24),
            label('Apariencia'),
            Panel(
              children: [
                padded(
                  Consumer(
                    builder: (context, ref, child) => Segmented<ThemeMode>(
                      options: [
                        for (final m in ThemeMode.values) (m, _themeLabels[m]!),
                      ],
                      selected: ref.watch(themeProvider),
                      onChanged: (m) =>
                          ref.read(themeProvider.notifier).setTheme(m),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            label('Cuenta'),
            Panel(
              inset: 32,
              children: [
                _ActionRow(
                  icon: Icons.logout_rounded,
                  label: 'Cerrar sesión',
                  color: p.t1,
                  iconColor: p.t2,
                  onTap: _confirmLogout,
                ),
                _ActionRow(
                  icon: Icons.delete_outline_rounded,
                  label: 'Eliminar cuenta',
                  color: p.red,
                  iconColor: p.red,
                  onTap: _confirmDeleteAccount,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: candelaType(
                  size: 15,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: candelaType(
                    size: 15,
                    weight: FontWeight.w500,
                    color: p.t1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: candelaType(size: 13, color: p.t2)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
