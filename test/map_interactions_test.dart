import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide UserLocation;

import 'package:candela_front/app/map/map_components.dart';
import 'package:candela_front/config.dart';
import 'package:candela_front/models.dart';
import 'package:candela_front/providers/places_provider.dart';
import 'package:candela_front/theme.dart';

Place _place(String id, {bool active = false, int people = 0}) => Place(
  placeId: id,
  name: 'Lugar $id',
  category: 'BAR',
  lat: 10.9,
  lon: -74.8,
  geofenceMeters: 50,
  isVerified: true,
  isActive: active,
  isFollowed: false,
  activeCheckinsCount: people,
  followerCount: 0,
);

OpenPlan _plan(String planId, String placeId) => OpenPlan.fromJson({
  'plan_id': planId,
  'visibility': 'PUBLIC',
  'deadline_hours': 2,
  'deadline_at': '2026-12-09T22:00:00Z',
  'creator': {'user_id': 'u1', 'username': 'ana'},
  'place': {
    'place_id': placeId,
    'name': 'Lugar $placeId',
    'category': 'BAR',
    'lat': 11.0,
    'lon': -74.7,
  },
  'participant_count': 1,
});

List<Map<String, dynamic>> _features(Map<String, dynamic> collection) {
  expect(collection['type'], 'FeatureCollection');
  return (collection['features'] as List).cast<Map<String, dynamic>>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pin bitmaps render as PNG', () async {
    const png = [0x89, 0x50, 0x4E, 0x47];
    final place = await renderPlaceIcon(
      _place('a', active: true, people: 9),
      CandelaPalette.night,
      2,
    );
    final plans = await renderPlansIcon(
      [_plan('p1', 'x')],
      CandelaPalette.day,
      2,
    );
    final badge = await renderPlansIcon(
      [_plan('p1', 'x')],
      CandelaPalette.day,
      2,
      badge: true,
    );
    for (final bytes in [place, plans, badge]) {
      expect(bytes.take(4), png);
    }
  });

  group('placesGeoJson', () {
    final places = [_place('a', active: true, people: 3), _place('b')];

    test('one point feature per place, id and [lon, lat]', () {
      final features = _features(placesGeoJson(places));
      expect(features.map((f) => f['id']), ['a', 'b']);
      expect(features.first['geometry'], {
        'type': 'Point',
        'coordinates': [-74.8, 10.9],
      });
    });

    test('active places are live with a pin bitmap, quiet ones are not', () {
      final [active, quiet] = _features(placesGeoJson(places));
      expect(active['properties'], {'live': 1, 'icon': placeIconName('a')});
      expect(quiet['properties'], {'live': 0});
    });

    test('active places with open plans carry the sage badge', () {
      final plans = plansByPlace([_plan('p1', 'a'), _plan('p2', 'b')]);
      final [active, quiet] = _features(placesGeoJson(places, plans));
      expect(active['properties']['badge'], plansIconName('a'));
      expect(quiet['properties'].containsKey('badge'), isFalse);
    });

    test('the source clusters and sums live places per cluster', () {
      final json = placesSource(places).toJson();
      expect(json['type'], 'geojson');
      expect(json['cluster'], isTrue);
      expect(json['clusterProperties'], {
        'live': [
          '+',
          ['get', 'live'],
        ],
      });
      expect(_features(json['data'] as Map<String, dynamic>), hasLength(2));
    });
  });

  group('plansGeoJson', () {
    final plans = plansByPlace([
      _plan('p1', 'x'),
      _plan('p2', 'x'),
      _plan('p3', 'y'),
    ]);

    test('groups plans by place, one pin each', () {
      final features = _features(plansGeoJson(plans));
      expect(features.map((f) => f['id']), ['x', 'y']);
      expect(features.first['properties'], {
        'count': 2,
        'icon': plansIconName('x'),
      });
    });

    test('places that show a badge get no separate pin', () {
      final features = _features(plansGeoJson(plans, badged: {'x'}));
      expect(features.map((f) => f['id']), ['y']);
    });
  });

  test('user position is only drawn for a real fix', () {
    expect(_features(userGeoJson(null)), isEmpty);
    expect(_features(userGeoJson(const UserLocation.fallback())), isEmpty);
    expect(_features(userGeoJson(const UserLocation(1, 2))), hasLength(1));
  });

  group('parseFeatureTap', () {
    test('routes each layer to its target with the feature id', () {
      expect(parseFeatureTap(clusterLayerId, '7'), (MapTarget.cluster, '7'));
      expect(parseFeatureTap(quietLayerId, 'a'), (MapTarget.place, 'a'));
      expect(parseFeatureTap(activeLayerId, 'a'), (MapTarget.place, 'a'));
      expect(parseFeatureTap(plansLayerId, 'x'), (MapTarget.plans, 'x'));
      expect(parseFeatureTap(badgeLayerId, 'x'), (MapTarget.plans, 'x'));
    });

    test('ignores basemap and decoration layers', () {
      expect(parseFeatureTap('road-major', '1'), isNull);
      expect(parseFeatureTap(clusterCountLayerId, '1'), isNull);
      expect(parseFeatureTap('user-dot', 'me'), isNull);
    });
  });

  group('mapStyleFor', () {
    test('defaults to the bundled asset per brightness', () {
      expect(mapStyleDarkUrl, isEmpty);
      expect(mapStyleLightUrl, isEmpty);
      expect(mapStyleFor(dark: true), 'assets/map/style_night.json');
      expect(mapStyleFor(dark: false), 'assets/map/style_day.json');
    });

    test('an override URL wins for its brightness only', () {
      const dark = 'https://example.com/dark.json';
      expect(mapStyleFor(dark: true, darkUrl: dark), dark);
      expect(
        mapStyleFor(dark: false, darkUrl: dark),
        'assets/map/style_day.json',
      );
    });
  });

  group('gestures', () {
    final map = candelaMap(
      style: mapStyleFor(dark: true),
      palette: CandelaPalette.night,
      initialCamera: const CameraPosition(target: LatLng(10.9, -74.8)),
    );

    test('rotation is on and the camera is tracked for the bearing', () {
      expect(map.rotateGesturesEnabled, isTrue);
      expect(map.trackCameraPosition, isTrue);
      expect(map.compassEnabled, isFalse);
    });

    test('pan and zoom stay on, tilt is off', () {
      expect(map.scrollGesturesEnabled, isTrue);
      expect(map.zoomGesturesEnabled, isTrue);
      expect(map.tiltGesturesEnabled, isFalse);
    });

    test('reset-north shows only while rotated', () {
      expect(isRotated(0), isFalse);
      expect(isRotated(359.9), isFalse);
      expect(isRotated(45), isTrue);
      expect(isRotated(-30), isTrue);
    });
  });
}
