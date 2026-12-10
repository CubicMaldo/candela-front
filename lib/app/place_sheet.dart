import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/network_providers.dart';
import '../providers/places_provider.dart';
import '../router/routes.dart';
import '../services/auth_service.dart' show ApiException;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../models.dart';
import 'widgets.dart';
import 'photo_viewer.dart';
import 'report_dialog.dart';

Future<void> showPlaceSheet(BuildContext context, Place place) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => _PlaceSheet(place: place),
  );
}

/// A place at `/places/:placeId`, with the same content as [showPlaceSheet].
class PlaceDetailScreen extends ConsumerWidget {
  final String placeId;
  const PlaceDetailScreen({required this.placeId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(placeDetailProvider(placeId)).value;
    return Scaffold(
      body: SafeArea(
        child: place != null
            ? _PlaceBody(
                place: place,
                inSheet: false,
                leading: const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: CandelaBackButton(),
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      spacingScreen,
                      8,
                      spacingScreen,
                      0,
                    ),
                    child: CandelaBackButton(),
                  ),
                  Expanded(
                    child: AsyncView<Place>(
                      future: ref.watch(placeDetailProvider(placeId).future),
                      errorTitle: 'No se pudo cargar el lugar',
                      loading: const ListSkeleton(),
                      onRetry: () =>
                          ref.invalidate(placeDetailProvider(placeId)),
                      builder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _PlaceSheet extends ConsumerWidget {
  final Place place;
  const _PlaceSheet({required this.place});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final detail = ref.watch(placeDetailProvider(place.placeId)).value ?? place;
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.3,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(radiusSheet),
            ),
            boxShadow: p.lift,
          ),
          child: _PlaceBody(
            place: detail,
            inSheet: true,
            controller: scrollController,
            leading: Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: p.line2,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlaceBody extends ConsumerStatefulWidget {
  final Place place;
  final bool inSheet;
  final ScrollController? controller;
  final Widget leading;
  const _PlaceBody({
    required this.place,
    required this.inSheet,
    required this.leading,
    this.controller,
  });

  @override
  ConsumerState<_PlaceBody> createState() => _PlaceBodyState();
}

class _PlaceBodyState extends ConsumerState<_PlaceBody> {
  late final Future<List<CheckInEvent>> _events = ref
      .read(feedApiProvider)
      .getEventFeed(widget.place.placeId);
  bool _followBusy = false;

  Future<void> _toggleFollow() async {
    if (_followBusy) return;
    final place = widget.place;
    final container = ProviderScope.containerOf(context, listen: false);
    HapticFeedback.lightImpact();
    setState(() => _followBusy = true);
    try {
      final api = container.read(placesApiProvider);
      await (place.isFollowed
          ? api.unfollowPlace(place.placeId)
          : api.followPlace(place.placeId));
      container
        ..invalidate(placeDetailProvider(place.placeId))
        ..invalidate(nearbyPlacesProvider);
      await container.read(placeDetailProvider(place.placeId).future);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  void _checkIn() {
    final router = GoRouter.of(context);
    if (widget.inSheet) Navigator.pop(context);
    router.push(Routes.checkin, extra: widget.place);
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    return ListView(
      controller: widget.controller,
      padding: EdgeInsets.fromLTRB(
        spacingScreen,
        8,
        spacingScreen,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        widget.leading,
        _Header(place: place, busy: _followBusy, onFollowTap: _toggleFollow),
        if (place.liveLeft case final left?) ...[
          const SizedBox(height: 16),
          _LiveRow(people: place.activeCheckinsCount, left: left),
        ],
        _Gallery(future: _events),
        const SizedBox(height: 20),
        if (place.isActive)
          CandelaButton(
            label: 'Hacer check-in aquí',
            kind: ButtonKind.checkIn,
            onTap: _checkIn,
          ),
        const SizedBox(height: 4),
        Center(
          child: CandelaButton(
            label: 'Reportar este lugar',
            kind: ButtonKind.quiet,
            height: 40,
            expand: false,
            onTap: () => showReportDialog(
              context,
              targetType: 'PLACE',
              targetId: place.placeId,
              targetName: place.name,
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final Place place;
  final bool busy;
  final VoidCallback onFollowTap;
  const _Header({
    required this.place,
    required this.busy,
    required this.onFollowTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final where = place.distance == null
        ? categoryLabel(place.category)
        : '${categoryLabel(place.category)} a ${distanceLabel(place.distance!)} de ti';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.name,
                style: candelaType(
                  size: 28,
                  weight: FontWeight.w500,
                  color: p.t1,
                ),
              ),
              const SizedBox(height: 4),
              Text(where, style: candelaType(size: 13, color: p.t2)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        CandelaButton(
          label: place.isFollowed ? 'Siguiendo' : 'Seguir',
          icon: place.isFollowed ? Icons.check_rounded : Icons.add_rounded,
          kind: ButtonKind.secondary,
          height: 36,
          expand: false,
          loading: busy,
          onTap: onFollowTap,
        ),
      ],
    );
  }
}

class _LiveRow extends StatelessWidget {
  final int people;
  final Duration left;
  const _LiveRow({required this.people, required this.left});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Mecha(
            left: Mecha.fraction(left, liveWindow),
            size: 20,
            strokeWidth: 2,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  people == 1 ? '1 persona ahora' : '$people personas ahora',
                  style: candelaType(
                    size: 15,
                    weight: FontWeight.w500,
                    color: p.ink,
                    tabular: true,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Se apaga en ${leftLabel(left)} si nadie más llega',
                  style: candelaType(size: 13, color: p.t2, tabular: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  final Future<List<CheckInEvent>> future;
  const _Gallery({required this.future});

  static String _friendsHere(List<String> names) => switch (names.length) {
    1 => '${names[0]} está aquí',
    2 => '${names[0]} y ${names[1]} están aquí',
    _ => '${names[0]}, ${names[1]} y ${names.length - 2} más están aquí',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AsyncView<List<CheckInEvent>>(
      future: future,
      errorTitle: 'No se pudo cargar la actividad',
      builder: (events) {
        final friends = <String>{
          for (final e in events)
            if (e.user.isFriend) e.user.username,
        }.toList();
        final photos = events.where((e) => e.photoUrl != null).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (friends.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  AvatarStack(
                    usernames: friends.take(3).toList(),
                    size: 28,
                    ringColor: p.sheet,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _friendsHere(friends),
                      style: candelaType(size: 13, color: p.t1),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Fotos de esta noche',
                    style: candelaType(
                      size: 17,
                      weight: FontWeight.w500,
                      color: p.t1,
                    ),
                  ),
                ),
                if (photos.isNotEmpty)
                  Text(
                    photos.length == 1 ? '1 foto' : '${photos.length} fotos',
                    style: candelaType(size: 13, color: p.t3),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (photos.isEmpty)
              Text(
                'Sé el primero en llegar',
                style: candelaType(size: 15, color: p.t2),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: photos.length,
                itemBuilder: (context, i) => _GalleryTile(event: photos[i]),
              ),
          ],
        );
      },
    );
  }
}

class _GalleryTile extends StatelessWidget {
  final CheckInEvent event;
  const _GalleryTile({required this.event});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showPhotoViewer(context, event),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radiusMedium),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: event.photoUrl!,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => ColoredBox(color: context.palette.s2),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .5, 1],
                  colors: [
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x8C000000),
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    children: [
                      Mecha(
                        left: Mecha.fraction(event.liveLeft, liveWindow),
                        size: 12,
                        color: Colors.white,
                        track: false,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '@${event.user.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: candelaType(
                            size: 12,
                            weight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
