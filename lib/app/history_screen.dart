import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import '../providers/profile_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart';
import 'widgets.dart';

/// Full check-in history for the current user, from GET /api/me/check-ins.
/// While a photo's event is still active it can be pinned as permanent
/// (PATCH /api/checkins/:id/permanent); once the event closes the API rejects
/// the change and the decision is final.
class CheckInHistoryScreen extends ConsumerWidget {
  const CheckInHistoryScreen({super.key});

  Future<void> _togglePermanent(BuildContext context, MyCheckIn checkIn) async {
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final permanent = await container
          .read(checkInApiProvider)
          .setPhotoPermanent(checkIn.checkinId, !checkIn.photoIsPermanent);
      container
        ..invalidate(myCheckInsProvider)
        ..invalidate(myProfileProvider);
      if (!context.mounted) return;
      showToast(
        context,
        permanent
            ? 'Foto guardada en tu historial.'
            : 'La foto vuelve a ser efímera.',
      );
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ScreenHeader(title: 'Tu historial', showBack: true),
            Expanded(
              child: AsyncView<List<MyCheckIn>>(
                future: ref.watch(myCheckInsProvider.future),
                errorTitle: 'No se pudo cargar tu historial',
                loading: const ListSkeleton(),
                onRetry: () => ref.invalidate(myCheckInsProvider),
                builder: (events) {
                  if (events.isEmpty) {
                    return const EmptyState(
                      icon: Icons.history_rounded,
                      title: 'Aún no tienes check-ins',
                      message: 'Cuando te prendas en un lugar, lo verás aquí.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      spacingScreen,
                      8,
                      spacingScreen,
                      24,
                    ),
                    itemCount: events.length,
                    separatorBuilder: (_, _) => const Hairline(inset: 56),
                    itemBuilder: (_, i) => _HistoryRow(
                      checkIn: events[i],
                      onTogglePermanent: () =>
                          _togglePermanent(context, events[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final MyCheckIn checkIn;
  final VoidCallback onTogglePermanent;
  const _HistoryRow({required this.checkIn, required this.onTogglePermanent});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final photoUrl = checkIn.photoUrl;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(radiusSmall),
            child: SizedBox(
              width: 44,
              height: 44,
              child: photoUrl != null
                  ? CachedNetworkImage(
                      imageUrl: photoUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const _MarkTile(),
                    )
                  : const _MarkTile(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  checkIn.place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: candelaType(
                    size: 15,
                    weight: FontWeight.w500,
                    color: p.t1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${timeAgo(checkIn.checkedInAt)} · +${checkIn.pointsAwarded} pts',
                  style: candelaType(size: 13, color: p.t2, tabular: true),
                ),
              ],
            ),
          ),
          if (photoUrl != null)
            IconButton(
              onPressed: onTogglePermanent,
              tooltip: checkIn.photoIsPermanent
                  ? 'Quitar de permanentes'
                  : 'Guardar como permanente',
              icon: Icon(
                checkIn.photoIsPermanent
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                size: 18,
                color: checkIn.photoIsPermanent ? p.t1 : p.t3,
              ),
            ),
        ],
      ),
    );
  }
}

class _MarkTile extends StatelessWidget {
  const _MarkTile();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      color: p.s2,
      alignment: Alignment.center,
      child: BrandMark(size: 20, color: p.t3, point: p.t3),
    );
  }
}
