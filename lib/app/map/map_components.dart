import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide UserLocation;
import '../../theme.dart';
import '../../models.dart';
import '../../config.dart';
import '../../providers/places_provider.dart' show UserLocation;
import '../widgets.dart';
import '../place_sheet.dart';

const placesSourceId = 'places';
const plansSourceId = 'plans';
const userSourceId = 'user';
const clusterLayerId = 'places-clusters';
const clusterCountLayerId = 'places-cluster-count';
const quietLayerId = 'places-quiet';
const activeLayerId = 'places-active';
const badgeLayerId = 'places-plans-badge';
const plansLayerId = 'plans-pins';

/// Vector glyphs served next to the OpenFreeMap tiles. Map text drawn by
/// MapLibre (cluster counts) cannot use the bundled Bricolage.
const mapGlyphFont = ['Noto Sans Regular'];

/// The basemap for the effective brightness: the build's override URL, or the
/// bundled style asset.
String mapStyleFor({
  required bool dark,
  String darkUrl = mapStyleDarkUrl,
  String lightUrl = mapStyleLightUrl,
}) {
  final url = dark ? darkUrl : lightUrl;
  return url.isNotEmpty
      ? url
      : 'assets/map/style_${dark ? 'night' : 'day'}.json';
}

/// Whether the map is turned away from north enough to offer a reset.
bool isRotated(double bearing) {
  final b = bearing % 360;
  return b > .5 && b < 359.5;
}

String placeIconName(String placeId) => 'place:$placeId';
String plansIconName(String placeId) => 'plans:$placeId';

Map<String, dynamic> _feature(
  String id,
  double lat,
  double lon,
  Map<String, dynamic> properties,
) => {
  'type': 'Feature',
  'id': id,
  'geometry': {
    'type': 'Point',
    'coordinates': [lon, lat],
  },
  'properties': properties,
};

Map<String, dynamic> _collection(List<Map<String, dynamic>> features) => {
  'type': 'FeatureCollection',
  'features': features,
};

/// Open plans grouped by place, in first-seen order.
Map<String, List<OpenPlan>> plansByPlace(List<OpenPlan> plans) {
  final groups = <String, List<OpenPlan>>{};
  for (final plan in plans) {
    (groups[plan.placeId] ??= []).add(plan);
  }
  return groups;
}

/// One point per place, keyed by place id. `live` is 1 for active places so
/// clusters can sum it; active places name their pin bitmap in `icon` and,
/// with open plans, their sage badge in `badge`.
Map<String, dynamic> placesGeoJson(
  List<Place> places, [
  Map<String, List<OpenPlan>> plans = const {},
]) => _collection([
  for (final place in places)
    _feature(place.placeId, place.lat, place.lon, {
      'live': place.isActive ? 1 : 0,
      if (place.isActive) 'icon': placeIconName(place.placeId),
      if (place.isActive && plans.containsKey(place.placeId))
        'badge': plansIconName(place.placeId),
    }),
]);

/// The clustered places source; `live` in a cluster counts its active places.
GeojsonSourceProperties placesSource(
  List<Place> places, [
  Map<String, List<OpenPlan>> plans = const {},
]) => GeojsonSourceProperties(
  data: placesGeoJson(places, plans),
  cluster: true,
  clusterRadius: 44,
  clusterMaxZoom: 15,
  clusterProperties: const {
    'live': [
      '+',
      ['get', 'live'],
    ],
  },
);

/// One sage pin per place with open plans, keyed by place id. Places in
/// [badged] carry their plans as a badge on the place pin instead.
Map<String, dynamic> plansGeoJson(
  Map<String, List<OpenPlan>> plans, {
  Set<String> badged = const {},
}) => _collection([
  for (final MapEntry(key: placeId, value: group) in plans.entries)
    if (!badged.contains(placeId))
      _feature(placeId, group.first.lat, group.first.lon, {
        'count': group.length,
        'icon': plansIconName(placeId),
      }),
]);

Map<String, dynamic> userGeoJson(UserLocation? location) => _collection([
  if (location != null && !location.isFallback)
    _feature('me', location.lat, location.lon, const {}),
]);

enum MapTarget { cluster, place, plans }

/// What a feature tap on [layerId] opens, and the place id it carries.
(MapTarget, String)? parseFeatureTap(String layerId, String id) =>
    switch (layerId) {
      clusterLayerId => (MapTarget.cluster, id),
      quietLayerId || activeLayerId => (MapTarget.place, id),
      plansLayerId || badgeLayerId => (MapTarget.plans, id),
      _ => null,
    };

/// The Candela map: pan, zoom and rotate (the screen offers reset-north), no
/// tilt, and the camera tracked so the screen can follow the bearing.
MapLibreMap candelaMap({
  required String style,
  required CameraPosition initialCamera,
  required CandelaPalette palette,
  MapCreatedCallback? onMapCreated,
  OnStyleLoadedCallback? onStyleLoaded,
  OnCameraMoveCallback? onCameraMove,
}) => MapLibreMap(
  styleString: style,
  initialCameraPosition: initialCamera,
  onMapCreated: onMapCreated,
  onStyleLoadedCallback: onStyleLoaded,
  onCameraMove: onCameraMove,
  trackCameraPosition: true,
  rotateGesturesEnabled: true,
  tiltGesturesEnabled: false,
  compassEnabled: false,
  attributionButtonPosition: AttributionButtonPosition.bottomLeft,
  attributionButtonColor: palette.t3,
  foregroundLoadColor: palette.bg,
);

/// Adds the Candela sources and layers to a freshly loaded style, empty;
/// [pushMapData] fills them.
Future<void> addMapLayers(MapLibreMapController map, CandelaPalette p) async {
  const notCluster = [
    '!',
    ['has', 'point_count'],
  ];
  const pinOffset = [-_pinColumn / 2, 0.0];
  await map.addSource(placesSourceId, placesSource(const []));
  await map.addGeoJsonSource(plansSourceId, _collection(const []));
  await map.addGeoJsonSource(userSourceId, _collection(const []));
  await map.addCircleLayer(
    placesSourceId,
    quietLayerId,
    CircleLayerProperties(
      circleRadius: 3,
      circleColor: p.t3.toHexStringRGB(),
      circleOpacity: .6,
    ),
    filter: [
      'all',
      notCluster,
      [
        '==',
        ['get', 'live'],
        0,
      ],
    ],
  );
  await map.addCircleLayer(
    placesSourceId,
    clusterLayerId,
    CircleLayerProperties(
      circleRadius: [
        'step',
        ['get', 'point_count'],
        13,
        10,
        16,
        50,
        20,
      ],
      circleColor: p.s1.toHexStringRGB(),
      circleStrokeWidth: 1.5,
      circleStrokeColor: [
        'case',
        [
          '>',
          ['get', 'live'],
          0,
        ],
        p.ember.toHexStringRGB(),
        p.t3.toHexStringRGB(),
      ],
    ),
    filter: ['has', 'point_count'],
  );
  await map.addSymbolLayer(
    placesSourceId,
    clusterCountLayerId,
    SymbolLayerProperties(
      textField: ['get', 'point_count_abbreviated'],
      textFont: mapGlyphFont,
      textSize: 12,
      textColor: p.t1.toHexStringRGB(),
      textAllowOverlap: true,
      textIgnorePlacement: true,
    ),
    filter: ['has', 'point_count'],
    enableInteraction: false,
  );
  await map.addSymbolLayer(
    plansSourceId,
    plansLayerId,
    const SymbolLayerProperties(
      iconImage: ['get', 'icon'],
      iconAnchor: 'left',
      iconOffset: pinOffset,
      iconAllowOverlap: true,
      iconIgnorePlacement: true,
    ),
  );
  await map.addSymbolLayer(
    placesSourceId,
    activeLayerId,
    const SymbolLayerProperties(
      iconImage: ['get', 'icon'],
      iconAnchor: 'left',
      iconOffset: pinOffset,
      iconAllowOverlap: true,
      iconIgnorePlacement: true,
    ),
    filter: [
      'all',
      notCluster,
      [
        '==',
        ['get', 'live'],
        1,
      ],
    ],
  );
  await map.addSymbolLayer(
    placesSourceId,
    badgeLayerId,
    const SymbolLayerProperties(
      iconImage: ['get', 'badge'],
      iconAnchor: 'top-left',
      iconOffset: [_pinColumn / 2 + _labelGap, _pinColumn / 2 + 2],
      iconAllowOverlap: true,
      iconIgnorePlacement: true,
    ),
    filter: [
      'all',
      notCluster,
      ['has', 'badge'],
    ],
  );
  await map.addCircleLayer(
    userSourceId,
    'user-halo',
    CircleLayerProperties(
      circleRadius: 10,
      circleColor: p.t1.toHexStringRGB(),
      circleOpacity: .14,
    ),
    enableInteraction: false,
  );
  await map.addCircleLayer(
    userSourceId,
    'user-dot',
    CircleLayerProperties(
      circleRadius: 5,
      circleColor: p.t1.toHexStringRGB(),
      circleStrokeWidth: 2,
      circleStrokeColor: p.bg.toHexStringRGB(),
    ),
    enableInteraction: false,
  );
}

/// Renders the pin bitmaps for [places] and [plans] and replaces the data of
/// the sources [addMapLayers] created.
Future<void> pushMapData(
  MapLibreMapController map, {
  required List<Place> places,
  required List<OpenPlan> plans,
  required UserLocation? user,
  required CandelaPalette palette,
  required double pixelRatio,
}) async {
  final groups = plansByPlace(plans);
  final live = [
    for (final place in places)
      if (place.isActive) place,
  ];
  final badged = {for (final place in live) place.placeId};
  final icons = <String, Future<Uint8List>>{
    for (final place in live)
      placeIconName(place.placeId): renderPlaceIcon(place, palette, pixelRatio),
    for (final MapEntry(key: placeId, value: group) in groups.entries)
      plansIconName(placeId): renderPlansIcon(
        group,
        palette,
        pixelRatio,
        badge: badged.contains(placeId),
      ),
  };
  await Future.wait([
    for (final MapEntry(key: name, value: bytes) in icons.entries)
      bytes.then((b) => map.addImage(name, b, false, pixelRatio)),
  ]);
  await map.setGeoJsonSource(placesSourceId, placesGeoJson(places, groups));
  await map.setGeoJsonSource(
    plansSourceId,
    plansGeoJson(groups, badged: badged),
  );
  await map.setGeoJsonSource(userSourceId, userGeoJson(user));
}

const _pinColumn = 30.0;
const _labelGap = 6.0;
const _labelMaxWidth = 200.0;
const _labelPadding = EdgeInsets.fromLTRB(8, 5, 8, 5);

String _plansLabel(int n) => n == 1 ? '1 plan abierto' : '$n planes abiertos';

TextPainter _text(String text, TextStyle style, double maxWidth) => TextPainter(
  text: TextSpan(text: text, style: style),
  maxLines: 1,
  ellipsis: '…',
  textDirection: TextDirection.ltr,
)..layout(maxWidth: maxWidth);

/// A floating label card: rows of a leading text and an optional trailing
/// one, which the leading text yields its width to.
class _Card {
  _Card(List<(String, TextStyle, String?, TextStyle?)> rows, this.palette) {
    for (final (lead, leadStyle, trail, trailStyle) in rows) {
      final t = trail == null
          ? null
          : _text(trail, trailStyle!, _labelMaxWidth);
      final room = _labelMaxWidth - (t == null ? 0 : t.width + _labelGap);
      _rows.add((_text(lead, leadStyle, room), t));
    }
  }

  final CandelaPalette palette;
  final _rows = <(TextPainter, TextPainter?)>[];

  double _rowWidth((TextPainter, TextPainter?) row) =>
      row.$1.width + (row.$2 == null ? 0 : _labelGap + row.$2!.width);

  Size get size => Size(
    _rows.map(_rowWidth).fold(0.0, math.max) + _labelPadding.horizontal,
    _rows.fold(0.0, (h, r) => h + r.$1.height) + _labelPadding.vertical,
  );

  void paint(Canvas canvas, Offset origin) {
    final rect = RRect.fromRectAndRadius(
      origin & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, Paint()..color = palette.s1.withValues(alpha: .92));
    canvas.drawRRect(
      rect.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = palette.line,
    );
    var y = origin.dy + _labelPadding.top;
    for (final (lead, trail) in _rows) {
      final x = origin.dx + _labelPadding.left;
      lead.paint(canvas, Offset(x, y));
      trail?.paint(canvas, Offset(x + lead.width + _labelGap, y));
      y += lead.height;
    }
  }
}

Future<Uint8List> _rasterize(
  Size size,
  double pixelRatio,
  void Function(Canvas canvas) paint,
) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder)..scale(pixelRatio));
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * pixelRatio).ceil(),
    (size.height * pixelRatio).ceil(),
  );
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Pin column, gap and [card], with the pin centred vertically: the symbol
/// layers anchor the bitmap at its left edge shifted by half the column.
Future<Uint8List> _pinWithCard(
  _Card card,
  double pixelRatio,
  void Function(Canvas canvas, Offset center) pin,
) {
  final cardSize = card.size;
  final size = Size(
    _pinColumn + _labelGap + cardSize.width,
    math.max(_pinColumn, cardSize.height),
  );
  return _rasterize(size, pixelRatio, (canvas) {
    pin(canvas, Offset(_pinColumn / 2, size.height / 2));
    card.paint(
      canvas,
      Offset(_pinColumn + _labelGap, (size.height - cardSize.height) / 2),
    );
  });
}

/// A live place: an ember inside its mecha, sized by the people present, the
/// ring burning down with the time the place has left.
void paintEmberPin(
  Canvas canvas,
  Offset center,
  CandelaPalette p, {
  required int people,
  Duration? left,
}) {
  final size = emberPinSize(people);
  const stroke = 2.0;
  final fraction = (left == null ? 1.0 : Mecha.fraction(left, liveWindow))
      .clamp(0.001, 0.999);
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: size / 2 - stroke / 2),
    -math.pi / 2,
    2 * math.pi * fraction,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = p.ink,
  );
  final core = size * .42 / 2;
  canvas.drawCircle(center, core + 1.5, Paint()..color = p.bg);
  canvas.drawCircle(center, core, Paint()..color = p.ember);
}

double emberPinSize(int people) => people < 8 ? 22 : (people < 16 ? 26 : 30);

/// The bitmap of an active place: [paintEmberPin] and a card with its name
/// and the people there now.
Future<Uint8List> renderPlaceIcon(
  Place place,
  CandelaPalette p,
  double pixelRatio,
) {
  final people = place.activeCheckinsCount;
  final card = _Card([
    (
      place.name,
      candelaType(size: 13, weight: FontWeight.w500, color: p.t1),
      people > 0 ? '$people' : null,
      candelaType(
        size: 13,
        weight: FontWeight.w500,
        color: p.ink,
        tabular: true,
      ),
    ),
  ], p);
  return _pinWithCard(
    card,
    pixelRatio,
    (canvas, center) =>
        paintEmberPin(canvas, center, p, people: people, left: place.liveLeft),
  );
}

/// The bitmap of the open plans at one place: a sage dot and a card with the
/// place name and the plan count, or with [badge] only the sage count, to hang
/// under the pin of an active place.
Future<Uint8List> renderPlansIcon(
  List<OpenPlan> plans,
  CandelaPalette p,
  double pixelRatio, {
  bool badge = false,
}) {
  final count = (
    _plansLabel(plans.length),
    candelaType(size: 11, weight: FontWeight.w500, color: p.sage),
    null,
    null,
  );
  if (badge) {
    final card = _Card([count], p);
    return _rasterize(card.size, pixelRatio, (c) => card.paint(c, Offset.zero));
  }
  final card = _Card([
    (
      plans.first.placeName,
      candelaType(size: 13, weight: FontWeight.w500, color: p.t1),
      null,
      null,
    ),
    count,
  ], p);
  return _pinWithCard(card, pixelRatio, (canvas, center) {
    canvas.drawCircle(center, 4.5, Paint()..color = p.bg);
    canvas.drawCircle(center, 3.5, Paint()..color = p.sage);
  });
}

class _QuietDot extends StatelessWidget {
  const _QuietDot();

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.palette.t3.withValues(alpha: .6),
    ),
  );
}

class LocationBanner extends StatelessWidget {
  final VoidCallback onTap;
  const LocationBanner({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.s1,
          borderRadius: BorderRadius.circular(radiusMedium),
          border: Border.all(color: p.line),
          boxShadow: p.liftSoft,
        ),
        child: Row(
          children: [
            Icon(Icons.location_off_outlined, size: 18, color: p.t2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Activa tu ubicación para ver lo que está prendido cerca',
                style: candelaType(size: 13, color: p.t1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Prendido ahora": title, live count, friends in candela and the category
/// chips. Sits over the map on a background scrim, or above the list.
class MapHeader extends StatelessWidget {
  final int people;
  final int livePlaces;
  final List<CheckInEvent> friends;
  final ValueChanged<List<CheckInEvent>> onTapFriends;
  final List<(String, String?)> categories;
  final String? category;
  final ValueChanged<String?> onCategory;
  final bool scrim;
  const MapHeader({
    super.key,
    required this.people,
    required this.livePlaces,
    required this.friends,
    required this.onTapFriends,
    required this.categories,
    required this.category,
    required this.onCategory,
    this.scrim = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final summary = people == 0
        ? 'Nadie en candela por ahora'
        : '$people ${people == 1 ? 'persona' : 'personas'} en $livePlaces ${livePlaces == 1 ? 'lugar' : 'lugares'}';
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        bottom: scrim ? 40 : 12,
      ),
      decoration: scrim
          ? BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  p.bg,
                  p.bg.withValues(alpha: .85),
                  p.bg.withValues(alpha: 0),
                ],
              ),
            )
          : BoxDecoration(color: p.bg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spacingScreen),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prendido ahora',
                        style: candelaType(
                          size: 28,
                          weight: FontWeight.w500,
                          color: p.t1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (people > 0) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.ember,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            summary,
                            style: candelaType(
                              size: 13,
                              color: p.t2,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (friends.isNotEmpty)
                  _FriendsPill(
                    friends: friends,
                    onTap: () => onTapFriends(friends),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: spacingScreen),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final (label, value) = categories[i];
                return _Chip(
                  label: label,
                  selected: category == value,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onCategory(value);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? p.t1 : p.s1.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(radiusSmall),
            border: selected ? null : Border.all(color: p.line),
          ),
          child: Text(
            label,
            style: candelaType(
              size: 13,
              weight: FontWeight.w500,
              color: selected ? p.onPrimary : p.t1,
            ),
          ),
        ),
      ),
    );
  }
}

class _FriendsPill extends StatelessWidget {
  final List<CheckInEvent> friends;
  final VoidCallback onTap;
  const _FriendsPill({required this.friends, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = friends.length;
    return Semantics(
      button: true,
      label: '$n ${n == 1 ? 'amigo' : 'amigos'} en candela',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          decoration: BoxDecoration(
            color: p.s1,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AvatarStack(
                usernames: [for (final e in friends.take(3)) e.user.username],
                size: 28,
                ringColor: p.s1,
              ),
              const SizedBox(width: 8),
              Text(
                n == 1 ? '1 amigo' : '$n amigos',
                style: candelaType(size: 13, color: p.t1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActiveFriendsSheet extends StatelessWidget {
  final List<CheckInEvent> friends;
  final ValueChanged<String> onTapPlace;
  const ActiveFriendsSheet({
    super.key,
    required this.friends,
    required this.onTapPlace,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(spacingScreen, 0, spacingScreen, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tu gente en candela ahora',
              style: candelaType(
                size: 17,
                weight: FontWeight.w500,
                color: p.t1,
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: friends.length,
                separatorBuilder: (_, _) => const Hairline(inset: 44),
                itemBuilder: (_, i) {
                  final e = friends[i];
                  return InkWell(
                    onTap: () => onTapPlace(e.place.placeId),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          UserAvatar(username: e.user.username, size: 32),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '@${e.user.username}',
                                  style: candelaType(
                                    size: 15,
                                    weight: FontWeight.w500,
                                    color: p.t1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'en ${e.place.name}',
                                  style: candelaType(size: 13, color: p.t2),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: p.t3,
                          ),
                        ],
                      ),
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

class OpenPlansSheet extends StatelessWidget {
  final List<OpenPlan> plans;
  final ValueChanged<OpenPlan> onJoin;
  const OpenPlansSheet({super.key, required this.plans, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final placeName = plans.isEmpty ? '' : plans.first.placeName;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(spacingScreen, 0, spacingScreen, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Planes en $placeName',
              style: candelaType(
                size: 17,
                weight: FontWeight.w500,
                color: p.t1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Únete a un plan abierto aquí',
              style: candelaType(size: 13, color: p.t2),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: plans.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: spacingCardGap),
                itemBuilder: (_, i) => OpenPlanCard(
                  plan: plans[i],
                  onJoin: () => onJoin(plans[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A place as a list row: its ember mecha when live, a quiet dot otherwise.
class PlaceRow extends StatelessWidget {
  final Place place;
  final String? distance;
  final VoidCallback onTap;
  const PlaceRow({
    required this.place,
    required this.onTap,
    this.distance,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final left = place.liveLeft;
    final sub = [categoryLabel(place.category), ?distance].join(' a ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 16,
              child: left != null
                  ? Mecha(
                      left: Mecha.fraction(left, liveWindow),
                      core: true,
                      color: p.ember,
                    )
                  : const Center(child: _QuietDot()),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: candelaType(
                      size: 17,
                      weight: FontWeight.w500,
                      color: p.t1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          sub,
                          style: candelaType(size: 13, color: p.t2),
                        ),
                      ),
                      if (place.isActive && place.activeCheckinsCount > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${place.activeCheckinsCount} en candela',
                          style: candelaType(
                            size: 13,
                            weight: FontWeight.w500,
                            color: p.ink,
                            tabular: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.chevron_right_rounded, size: 18, color: p.t3),
          ],
        ),
      ),
    );
  }
}

class PlacesListView extends StatelessWidget {
  final List<Place> places;
  final UserLocation reference;
  final Future<void> Function()? onRefresh;
  const PlacesListView({
    super.key,
    required this.places,
    required this.reference,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final sorted = places.toList()
      ..sort((a, b) => _distanceMeters(a).compareTo(_distanceMeters(b)));
    return RefreshIndicator(
      color: context.palette.t1,
      onRefresh: onRefresh ?? () async {},
      child: sorted.isEmpty
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: const Center(
                    child: EmptyState(
                      icon: Icons.location_off_outlined,
                      title: 'No encontramos lugares',
                      message:
                          'Prueba con otra categoría o desliza para actualizar',
                    ),
                  ),
                ),
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                spacingScreen,
                0,
                spacingScreen,
                bottomListGap(context),
              ),
              itemCount: sorted.length,
              separatorBuilder: (_, _) => const Hairline(inset: 28),
              itemBuilder: (_, i) => PlaceRow(
                place: sorted[i],
                distance: distanceLabel(_distanceMeters(sorted[i])),
                onTap: () => showPlaceSheet(context, sorted[i]),
              ),
            ),
    );
  }

  double _distanceMeters(Place place) => Geolocator.distanceBetween(
    reference.lat,
    reference.lon,
    place.lat,
    place.lon,
  );
}
