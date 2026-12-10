import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/feed_provider.dart';
import '../providers/places_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import 'widgets.dart';
import 'photo_viewer.dart';
import 'place_sheet.dart';
import 'user_profile_sheet.dart';

/// The "city scroll" — a near-seamless vertical feed of recent check-in photos
/// across the city (priority layer 1 = friends, 2 = followed places, 3 = city).
/// No likes, comments, or shares: Candela's feed is purely ambient discovery.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >
        _scrollCtrl.position.maxScrollExtent - 400) {
      ref.read(feedProvider.notifier).loadMore();
    }
  }

  Future<void> _refresh() => ref.read(feedProvider.notifier).refresh();

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(feedProvider).value;
    return SafeArea(
      bottom: false,
      child: page != null
          ? _buildFeed(context, page)
          : AsyncView<FeedPage>(
              future: ref.watch(feedProvider.future),
              errorTitle: 'No se pudo cargar el feed',
              loading: const FeedSkeleton(),
              onRetry: () => ref.invalidate(feedProvider),
              builder: (page) => _buildFeed(context, page),
            ),
    );
  }

  Widget _buildFeed(BuildContext context, FeedPage page) {
    final p = context.palette;
    final events = page.events;
    if (events.isEmpty) {
      return RefreshIndicator(
        color: p.t1,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [_FeedHeader(), SizedBox(height: 80), _EmptyFeed()],
        ),
      );
    }
    final perLayer = <int, int>{};
    for (final e in events) {
      if (e.priorityLayer case final l?) {
        perLayer[l] = (perLayer[l] ?? 0) + 1;
      }
    }
    return RefreshIndicator(
      color: p.t1,
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: bottomListGap(context)),
        itemCount: events.length + 1 + (page.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == 0) return const _FeedHeader();
          final index = i - 1;
          if (index >= events.length) {
            return const CandelaLoader(size: 22);
          }
          final event = events[index];
          final layer = event.priorityLayer;
          final previousLayer = index > 0
              ? events[index - 1].priorityLayer
              : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (layer != null && layer != previousLayer)
                _LayerHeader(layer, perLayer[layer] ?? 0),
              _FeedCard(event),
            ],
          );
        },
      ),
    );
  }
}

class _FeedHeader extends StatelessWidget {
  const _FeedHeader();

  @override
  Widget build(BuildContext context) {
    return const ScreenHeader(
      title: 'Barranquilla, ahora',
      subtitle: 'Fotos de las últimas 4 horas. Se apagan solas',
      large: false,
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.image_outlined,
      title: 'Todavía está tranquilo',
      message:
          'La noche es joven. Las fotos aparecen aquí cuando alguien hace check-in',
    );
  }
}

/// Separator between the feed's priority layers (spec §9.3).
class _LayerHeader extends StatelessWidget {
  final int layer;
  final int count;
  const _LayerHeader(this.layer, this.count);

  static const _labels = {
    1: 'Tu gente',
    2: 'Lugares que sigues',
    3: 'La ciudad',
  };

  @override
  Widget build(BuildContext context) {
    final label = _labels[layer];
    if (label == null) return const SizedBox.shrink();
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(spacingScreen, 16, spacingScreen, 12),
      child: Row(
        children: [
          Text(
            label,
            style: candelaType(size: 15, weight: FontWeight.w500, color: p.t1),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: candelaType(size: 13, color: p.t3, tabular: true),
          ),
        ],
      ),
    );
  }
}

class _FeedCard extends ConsumerWidget {
  final CheckInEvent event;
  const _FeedCard(this.event);

  Future<void> _openPlace(BuildContext context, WidgetRef ref) async {
    final place = await ref.read(
      placeDetailProvider(event.place.placeId).future,
    );
    if (context.mounted) showPlaceSheet(context, place);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () => event.photoUrl != null
              ? showPhotoViewer(context, event)
              : _openPlace(context, ref),
          child: AspectRatio(
            aspectRatio: 1 / 1.2,
            child: Hero(
              tag: 'checkin-photo-${event.checkinId}',
              child: FeedPhoto(photoUrl: event.photoUrl),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            spacingScreen,
            12,
            spacingScreen,
            20,
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => showUserProfileSheet(context, event.user.username),
                child: UserAvatar(username: event.user.username, size: 32),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () =>
                          showUserProfileSheet(context, event.user.username),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              '@${event.user.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: candelaType(
                                size: 15,
                                weight: FontWeight.w500,
                                color: p.t1,
                              ),
                            ),
                          ),
                          if (event.user.isFriend) ...[
                            const SizedBox(width: 6),
                            Text(
                              'amigo',
                              style: candelaType(size: 13, color: p.t3),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    GestureDetector(
                      onTap: () => _openPlace(context, ref),
                      child: Text(
                        'en ${event.place.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: candelaType(size: 13, color: p.t2),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (event.photoIsPermanent)
                Icon(Icons.push_pin_outlined, size: 14, color: p.t2)
              else
                Mecha(
                  left: Mecha.fraction(event.liveLeft, liveWindow),
                  size: 14,
                ),
              const SizedBox(width: 6),
              Text(
                timeAgo(event.checkedInAt),
                style: candelaType(size: 13, color: p.t3, tabular: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Feed photo; expired or missing photos fall back to a quiet placeholder.
class FeedPhoto extends StatelessWidget {
  final String? photoUrl;
  const FeedPhoto({super.key, required this.photoUrl});

  @override
  Widget build(BuildContext context) {
    final expired = _Expired(palette: context.palette);
    if (photoUrl == null) return expired;
    return CachedNetworkImage(
      imageUrl: photoUrl!,
      fit: BoxFit.cover,
      errorWidget: (_, _, _) => expired,
    );
  }
}

class _Expired extends StatelessWidget {
  final CandelaPalette palette;
  const _Expired({required this.palette});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.s2,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.hide_image_outlined, size: 28, color: palette.t3),
            const SizedBox(height: 6),
            Text(
              'Foto expirada',
              style: candelaType(size: 13, color: palette.t2),
            ),
          ],
        ),
      ),
    );
  }
}
