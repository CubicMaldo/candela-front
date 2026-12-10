part of 'profile_screen.dart';

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Skeleton(
      child: Padding(
        padding: EdgeInsets.fromLTRB(spacingScreen, 64, spacingScreen, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(height: 64, circle: true),
                SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 140, height: 24),
                    SizedBox(height: 8),
                    SkeletonBox(width: 120),
                  ],
                ),
              ],
            ),
            SizedBox(height: 28),
            Row(
              children: [
                SkeletonBox(width: 60, height: 36),
                SizedBox(width: 40),
                SkeletonBox(width: 60, height: 36),
                SizedBox(width: 40),
                SkeletonBox(width: 60, height: 36),
              ],
            ),
            SizedBox(height: 24),
            SkeletonBox(width: double.infinity, height: 180, radius: 14),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final int value;
  final String label;
  const _StatItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: candelaType(
            size: 28,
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

class _PanelRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final bool big;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _PanelRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.big = false,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            SizedBox.square(dimension: 20, child: Center(child: leading)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: candelaType(
                      size: big ? 17 : 15,
                      weight: FontWeight.w500,
                      color: p.t1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: candelaType(size: 13, color: p.t2, tabular: true),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _StreakRow extends StatelessWidget {
  final int weeks;
  final int weekCheckins;
  const _StreakRow({required this.weeks, required this.weekCheckins});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _PanelRow(
      big: true,
      leading: BrandMark(
        size: 20,
        color: weeks == 0 ? p.t3 : p.ink,
        point: weeks == 0 ? p.t3 : p.ember,
      ),
      title: switch (weeks) {
        0 => 'Sin racha activa',
        1 => '1 semana seguida',
        _ => '$weeks semanas seguidas',
      },
      subtitle: weeks == 0
          ? 'Empieza tu racha esta semana'
          : weekCheckins == 1
          ? '1 check-in esta semana'
          : '$weekCheckins check-ins esta semana',
    );
  }
}

/// Points stay private and collapsed: never the hero.
class _PointsRow extends StatelessWidget {
  final bool expanded;
  final int pointsTotal;
  final int pointsSeason;
  final VoidCallback onToggle;
  const _PointsRow({
    required this.expanded,
    required this.pointsTotal,
    required this.pointsSeason,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _PanelRow(
      onTap: onToggle,
      leading: Icon(Icons.lock_outline_rounded, size: 20, color: p.t2),
      title: 'Mis puntos',
      subtitle: expanded
          ? '$pointsTotal en total · $pointsSeason esta temporada'
          : 'Solo tú los ves',
      trailing: AnimatedRotation(
        turns: expanded ? .25 : 0,
        duration: const Duration(milliseconds: 160),
        child: Icon(Icons.chevron_right_rounded, size: 18, color: p.t3),
      ),
    );
  }
}

/// Rankings are opt-in only.
class _RankingRow extends ConsumerStatefulWidget {
  final bool optedIn;
  final VoidCallback onOptIn;
  const _RankingRow({required this.optedIn, required this.onOptIn});

  @override
  ConsumerState<_RankingRow> createState() => _RankingRowState();
}

class _RankingRowState extends ConsumerState<_RankingRow> {
  Future<RankingResponse>? _ranking;

  @override
  void didUpdateWidget(covariant _RankingRow old) {
    super.didUpdateWidget(old);
    if (widget.optedIn != old.optedIn) _ranking = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final icon = Icon(Icons.people_outline_rounded, size: 20, color: p.t2);
    if (!widget.optedIn) {
      return _PanelRow(
        onTap: widget.onOptIn,
        leading: icon,
        title: 'Ranking de amigos',
        subtitle: 'Apagado. Actívalo si quieres compararte',
        trailing: Icon(Icons.chevron_right_rounded, size: 18, color: p.t3),
      );
    }
    _ranking ??= ref.read(miscApiProvider).getFriendsRanking();
    return FutureBuilder<RankingResponse>(
      future: _ranking,
      builder: (context, snap) {
        final rank = snap.data?.userRank;
        return _PanelRow(
          leading: icon,
          title: 'Ranking de amigos',
          subtitle: rank != null
              ? 'Vas de #$rank entre tus amigos'
              : 'Aún no tienes posición',
        );
      },
    );
  }
}

class _RecentCheckIns extends StatelessWidget {
  final Future<List<MyCheckIn>> future;
  const _RecentCheckIns({required this.future});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<MyCheckIn>>(
      future: future,
      errorTitle: 'No se pudo cargar tu historial',
      builder: (events) {
        if (events.isEmpty) {
          return const EmptyState(
            icon: Icons.image_outlined,
            title: 'Aún no tienes check-ins',
            message: 'Tus visitas recientes van a aparecer aquí',
          );
        }
        final p = context.palette;
        return LayoutBuilder(
          builder: (context, constraints) {
            final tile = (constraints.maxWidth - 16) / 3;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  SizedBox(
                    width: tile,
                    child: i >= events.length
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  radiusSmall,
                                ),
                                child: SizedBox.square(
                                  dimension: tile,
                                  child: events[i].photoUrl == null
                                      ? ColoredBox(color: p.s2)
                                      : CachedNetworkImage(
                                          imageUrl: events[i].photoUrl!,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, _, _) =>
                                              ColoredBox(color: p.s2),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                events[i].place.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: candelaType(
                                  size: 13,
                                  weight: FontWeight.w500,
                                  color: p.t1,
                                ),
                              ),
                              Text(
                                timeAgo(events[i].checkedInAt),
                                style: candelaType(
                                  size: 11,
                                  weight: FontWeight.w500,
                                  color: p.t3,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
