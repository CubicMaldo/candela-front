import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/invalidation.dart';
import '../providers/network_providers.dart';
import '../providers/profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart' show ApiException;
import 'widgets.dart';
import 'report_dialog.dart';

/// Shows a public or partial profile for another user per FRONTEND_GUIDE.md §7.2
/// Respects points privacy (only shown if ranking_opt_in = true) and handles
/// mutual blocking transparently (404 -> "Usuario no encontrado").
void showUserProfileSheet(BuildContext context, String username) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          spacingScreen,
          10,
          spacingScreen,
          24,
        ),
        child: _UserProfileBody(username: username),
      ),
    ),
  );
}

/// Another user's profile at `/u/:username`, with the same content as
/// [showUserProfileSheet].
class UserProfileScreen extends StatelessWidget {
  final String username;
  const UserProfileScreen({required this.username, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            spacingScreen,
            8,
            spacingScreen,
            24,
          ),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: CandelaBackButton(),
            ),
            const SizedBox(height: 16),
            _UserProfileBody(username: username),
          ],
        ),
      ),
    );
  }
}

class _UserProfileBody extends ConsumerStatefulWidget {
  final String username;
  const _UserProfileBody({required this.username});

  @override
  ConsumerState<_UserProfileBody> createState() => _UserProfileBodyState();
}

class _UserProfileBodyState extends ConsumerState<_UserProfileBody> {
  bool _blocked = false;

  Future<void> _toggleBlock(PublicProfile profile) async {
    final willBlock = !_blocked;
    final confirmed = await showAdaptiveDialog<bool>(
      context: context,
      builder: (ctx) {
        final palette = ctx.palette;
        return AlertDialog.adaptive(
          title: Text(willBlock ? 'Bloquear usuario' : 'Desbloquear usuario'),
          content: Text(
            willBlock
                ? '¿Seguro que quieres bloquear a @${profile.username}? Ya no podrán ver tu actividad ni interactuar.'
                : '¿Quieres desbloquear a @${profile.username}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: willBlock ? palette.red : palette.primary,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(willBlock ? 'Bloquear' : 'Desbloquear'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    HapticFeedback.lightImpact();
    try {
      if (willBlock) {
        await container.read(usersApiProvider).blockUser(profile.userId);
        invalidateAfterSocialMutation(container.invalidate);
        if (!mounted) return;
        setState(() => _blocked = true);
        showToast(context, '@${profile.username} ha sido bloqueado.');
      } else {
        await container.read(usersApiProvider).unblockUser(profile.userId);
        invalidateAfterSocialMutation(container.invalidate);
        if (!mounted) return;
        setState(() => _blocked = false);
        showToast(context, '@${profile.username} ha sido desbloqueado.');
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  void _openReport(PublicProfile profile) {
    showReportDialog(
      context,
      targetType: 'USER',
      targetId: profile.userId,
      targetName: profile.username,
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (ref.watch(publicProfileProvider(widget.username))) {
      AsyncValue(:final value?) => _profile(value),
      AsyncValue(hasError: true) => _notFound(),
      _ => const SizedBox(height: 220, child: CandelaLoader.centered()),
    };
  }

  Widget _notFound() {
    final palette = context.palette;
    return SizedBox(
      height: 200,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_outlined, size: 36, color: palette.t3),
            const SizedBox(height: 12),
            Text(
              'Usuario no encontrado',
              style: candelaType(
                size: 17,
                weight: FontWeight.w500,
                color: palette.t1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'El perfil no está disponible.',
              style: candelaType(size: 13, color: palette.t2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profile(PublicProfile p) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(width: 40),
            UserAvatar(username: p.username, size: 72),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: palette.t2),
              onSelected: (action) {
                if (action == 'report') _openReport(p);
                if (action == 'block') _toggleBlock(p);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'report',
                  child: Row(
                    children: [
                      Icon(Icons.flag_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Denunciar usuario'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      Icon(
                        _blocked
                            ? Icons.lock_open_rounded
                            : Icons.block_rounded,
                        size: 18,
                        color: _blocked ? palette.t1 : palette.red,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _blocked ? 'Desbloquear usuario' : 'Bloquear usuario',
                        style: TextStyle(
                          color: _blocked ? palette.t1 : palette.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '@${p.username}',
          style: candelaType(
            size: 22,
            weight: FontWeight.w500,
            color: palette.t1,
          ),
        ),
        const SizedBox(height: 6),
        BadgeChip(p.badgeLevel),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _ProfileStat(
                value: '${p.checkInCount}',
                label: 'Check-ins',
              ),
            ),
            Expanded(
              child: _ProfileStat(
                value: '${p.streakWeeksCurrent}',
                label: 'Sem. racha',
              ),
            ),
            if (p.pointsTotal != null)
              Expanded(
                child: _ProfileStat(value: '${p.pointsTotal}', label: 'Puntos'),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _ProfileStat extends StatelessWidget {
  final String value;
  final String label;
  const _ProfileStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Text(
          value,
          style: candelaType(
            size: 22,
            weight: FontWeight.w500,
            color: p.t1,
            tabular: true,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: candelaType(size: 13, color: p.t2)),
      ],
    );
  }
}
