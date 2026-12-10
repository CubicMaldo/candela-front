import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/network_providers.dart';
import '../providers/profile_provider.dart';
import '../router/routes.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import 'widgets.dart';

part 'profile_widgets.dart';

/// Own profile — privacy-first by design. Points are collapsed and rankings
/// are opt-in; the weekly streak is the one number we celebrate by default.
class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends ConsumerState<MyProfileScreen> {
  bool _pointsExpanded = false;

  Future<User> _refresh() {
    ref.invalidate(myCheckInsProvider);
    return ref.refresh(myProfileProvider.future);
  }

  Future<void> _optIntoRankings() async {
    final invalidate = ProviderScope.containerOf(
      context,
      listen: false,
    ).invalidate;
    try {
      await ref.read(usersApiProvider).updateRankingOptIn(true);
      invalidate(myProfileProvider);
    } catch (_) {
      if (mounted) showToast(context, 'No se pudo activar los rankings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.t1,
        onRefresh: _refresh,
        child: AsyncView<User>(
          future: ref.watch(myProfileProvider.future),
          errorTitle: 'No se pudo cargar tu perfil',
          onRetry: _refresh,
          loading: const _ProfileSkeleton(),
          builder: (p) => ListView(
            padding: EdgeInsets.fromLTRB(
              spacingScreen,
              8,
              spacingScreen,
              bottomListGap(context),
            ),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: CircleIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Ajustes',
                  onTap: () => context.push(Routes.settings),
                ),
              ),
              Row(
                children: [
                  UserAvatar(username: p.username, size: 64),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@${p.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: candelaType(
                            size: 28,
                            weight: FontWeight.w500,
                            color: c.t1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        BadgeChip(p.badgeLevel),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _StatItem(value: p.checkInCount, label: 'Check-ins'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => context.push(Routes.friends),
                      child: _StatItem(value: p.friendsCount, label: 'Amigos'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatItem(
                      value: p.completedPlansCount,
                      label: 'Planes concretados',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Panel(
                inset: 32,
                children: [
                  _StreakRow(
                    weeks: p.streakWeeksCurrent,
                    weekCheckins: p.streakWeekCheckins,
                  ),
                  _PointsRow(
                    expanded: _pointsExpanded,
                    pointsTotal: p.pointsTotal,
                    pointsSeason: p.pointsSeason,
                    onToggle: () =>
                        setState(() => _pointsExpanded = !_pointsExpanded),
                  ),
                  _RankingRow(
                    optedIn: p.rankingOptIn,
                    onOptIn: _optIntoRankings,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Check-ins recientes',
                      style: candelaType(
                        size: 17,
                        weight: FontWeight.w500,
                        color: c.t1,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push(Routes.history),
                    child: Text(
                      'Ver todo',
                      style: candelaType(size: 13, color: c.t1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _RecentCheckIns(future: ref.watch(myCheckInsProvider.future)),
            ],
          ),
        ),
      ),
    );
  }
}
