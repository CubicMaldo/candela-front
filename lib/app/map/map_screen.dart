import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback, PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide UserLocation;
import '../../models.dart';
import '../../providers/feed_provider.dart';
import '../../providers/invalidation.dart';
import '../../providers/network_providers.dart';
import '../../providers/places_provider.dart';
import '../../providers/plans_provider.dart';
import '../../services/auth_service.dart' show ApiException;
import '../../services/location_service.dart';
import '../../theme.dart';
import '../widgets.dart';
import '../place_sheet.dart';
import 'map_components.dart';

/// The primary discovery surface — a full-screen map of nearby places. Active
/// places (recent check-in activity) burn in brasa; everything else fades into
/// the background. Category chips and a list-view toggle float above the map.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _categories = [
    ('Todos', null),
    ('Cafés', 'CAFE'),
    ('Comida', 'RESTAURANT'),
    ('Bares', 'BAR'),
    ('Rumba', 'NIGHTCLUB'),
    ('Parques', 'PARK'),
    ('Universidades', 'UNIVERSITY'),
  ];

  MapLibreMapController? _map;
  String? _style;
  bool _styleReady = false;
  bool _listView = false;
  bool _rotated = false;
  Future<void> _sync = Future.value();

  @override
  void initState() {
    super.initState();
    ref.listenManual(filteredPlacesProvider, (_, _) => _pushData());
    ref.listenManual(openPlansOnMapProvider, (_, _) => _pushData());
    ref.listenManual(userLocationProvider, (_, _) => _pushData());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final style = mapStyleFor(dark: context.palette.dark);
    if (style != _style) {
      _style = style;
      _styleReady = false;
    }
  }

  void _onMapCreated(MapLibreMapController map) {
    _map = map;
    _styleReady = false;
    map.onFeatureTapped.add(_onFeatureTap);
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null || !mounted) return;
    await addMapLayers(map, context.palette);
    _styleReady = true;
    _pushData();
  }

  void _pushData() {
    final map = _map;
    if (map == null || !_styleReady || !mounted) return;
    final places = ref.read(filteredPlacesProvider).value ?? const <Place>[];
    final plans = ref.read(openPlansOnMapProvider).value ?? const <OpenPlan>[];
    final user = ref.read(userLocationProvider).value;
    final palette = context.palette;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    _sync = _sync
        .then(
          (_) => pushMapData(
            map,
            places: places,
            plans: plans,
            user: user,
            palette: palette,
            pixelRatio: pixelRatio,
          ),
        )
        .onError<PlatformException>((_, _) {});
  }

  void _onFeatureTap(
    Point<double> _,
    LatLng at,
    String id,
    String layerId,
    Annotation? _,
  ) {
    final map = _map;
    switch (parseFeatureTap(layerId, id)) {
      case (MapTarget.cluster, _):
        map?.easeCamera(
          CameraUpdate.newLatLngZoom(at, (map.cameraPosition?.zoom ?? 14) + 2),
        );
      case (MapTarget.place, final placeId):
        final places = ref.read(filteredPlacesProvider).value ?? const [];
        for (final place in places) {
          if (place.placeId == placeId) {
            showPlaceSheet(context, place);
            return;
          }
        }
      case (MapTarget.plans, final placeId):
        final plans = ref.read(openPlansOnMapProvider).value ?? const [];
        final group = plansByPlace(plans)[placeId];
        if (group != null) _showOpenPlans(group);
      case null:
        return;
    }
  }

  void _onCameraMove(CameraPosition camera) {
    final rotated = isRotated(camera.bearing);
    if (rotated != _rotated) setState(() => _rotated = rotated);
  }

  void _resetNorth() {
    HapticFeedback.lightImpact();
    _map?.easeCamera(CameraUpdate.bearingTo(0));
  }

  void _toggleList() {
    HapticFeedback.lightImpact();
    setState(() {
      _listView = !_listView;
      _map = null;
      _styleReady = false;
      _rotated = false;
    });
  }

  Future<void> _joinOpenPlan(OpenPlan plan) async {
    HapticFeedback.lightImpact();
    try {
      await ref.read(plansApiProvider).joinPlan(plan.planId);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Te uniste al plan en ${plan.placeName}');
      invalidateAfterPlanMutation(ref.invalidate);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  void _showOpenPlans(List<OpenPlan> plans) {
    showModalBottomSheet(
      context: context,
      builder: (_) => OpenPlansSheet(plans: plans, onJoin: _joinOpenPlan),
    );
  }

  void _showActiveFriends(List<CheckInEvent> friends) {
    showModalBottomSheet(
      context: context,
      builder: (_) => ActiveFriendsSheet(
        friends: friends,
        onTapPlace: (placeId) async {
          Navigator.pop(context);
          final place = await ref.read(placeDetailProvider(placeId).future);
          if (mounted) showPlaceSheet(context, place);
        },
      ),
    );
  }

  Future<void> _onMyLocationTap() async {
    ref.invalidate(userLocationProvider);
    final location = await ref.read(userLocationProvider.future);
    if (!mounted) return;
    if (location.isFallback) {
      await LocationService.showLocationDisabledDialog(context);
      return;
    }
    _map?.easeCamera(
      CameraUpdate.newLatLngZoom(LatLng(location.lat, location.lon), 15),
    );
  }

  Future<void> _refresh() async {
    refreshMapLiveData(ref.invalidate);
    ref.invalidate(nearbyPlacesProvider);
    await ref.read(nearbyPlacesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ref.watch(filteredPlacesProvider);
    final location = ref.watch(userLocationProvider).value;
    final places = filtered.value;
    if (places == null || location == null) {
      return Scaffold(
        body: filtered.hasError
            ? EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'No se pudo cargar el mapa',
                message: 'Revisa tu conexión e inténtalo de nuevo',
                action: CandelaButton(
                  label: 'Reintentar',
                  icon: Icons.refresh_rounded,
                  kind: ButtonKind.secondary,
                  height: 40,
                  expand: false,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ref.invalidate(nearbyPlacesProvider);
                  },
                ),
              )
            : const CandelaLoader.centered(),
      );
    }
    final p = context.palette;
    final live = (ref.watch(nearbyPlacesProvider).value ?? const <Place>[])
        .where((place) => place.isActive);
    MapHeader header({required bool scrim}) => MapHeader(
      people: live.fold(0, (sum, place) => sum + place.activeCheckinsCount),
      livePlaces: live.length,
      friends: ref.watch(activeFriendsProvider).value ?? const [],
      onTapFriends: _showActiveFriends,
      categories: _categories,
      category: ref.watch(selectedCategoryProvider),
      onCategory: ref.read(selectedCategoryProvider.notifier).select,
      scrim: scrim,
    );
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: _listView
                  ? Column(
                      key: const ValueKey('places_list'),
                      children: [
                        header(scrim: false),
                        Expanded(
                          child: PlacesListView(
                            places: places,
                            reference: location,
                            onRefresh: _refresh,
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      key: const ValueKey('places_map'),
                      children: [
                        Positioned.fill(
                          child: candelaMap(
                            style: _style!,
                            palette: p,
                            initialCamera: CameraPosition(
                              target: LatLng(location.lat, location.lon),
                              zoom: location.isFallback ? 14 : 15,
                            ),
                            onMapCreated: _onMapCreated,
                            onStyleLoaded: _onStyleLoaded,
                            onCameraMove: _onCameraMove,
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: header(scrim: true),
                        ),
                        if (location.isFallback)
                          Positioned(
                            left: spacingScreen,
                            right: spacingScreen,
                            bottom: navBarClearance(context) + 120,
                            child: LocationBanner(
                              onTap: () =>
                                  LocationService.showLocationDisabledDialog(
                                    context,
                                  ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          Positioned(
            right: spacingScreen - 4,
            bottom: navBarClearance(context) - 4,
            child: Column(
              children: [
                if (!_listView && _rotated)
                  CircleIconButton(
                    icon: Icons.navigation_outlined,
                    size: 44,
                    tooltip: 'Apuntar al norte',
                    onTap: _resetNorth,
                  ),
                CircleIconButton(
                  icon: _listView
                      ? Icons.map_outlined
                      : Icons.format_list_bulleted_rounded,
                  size: 44,
                  tooltip: _listView ? 'Ver mapa' : 'Ver lista',
                  onTap: _toggleList,
                ),
                if (!_listView)
                  CircleIconButton(
                    icon: Icons.my_location_rounded,
                    size: 44,
                    tooltip: 'Mi ubicación',
                    onTap: _onMyLocationTap,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
