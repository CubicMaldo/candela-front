import 'enums.dart';
import 'helpers.dart';

// ─── Place ────────────────────────────────────────────────────────────────────
class Place {
  final String placeId;
  final String name;
  final String category;
  final double lat;
  final double lon;
  final bool isActive;
  final bool isFollowed;
  final int activeCheckinsCount;
  final DateTime? lastCheckinAt;
  final double? distance;

  const Place({
    required this.placeId,
    required this.name,
    required this.category,
    required this.lat,
    required this.lon,
    required this.isActive,
    required this.isFollowed,
    required this.activeCheckinsCount,
    this.lastCheckinAt,
    this.distance,
  });

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    placeId: (j['place_id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    category: (j['category'] ?? '').toString(),
    lat: (j['lat'] as num?)?.toDouble() ?? 0,
    lon: (j['lon'] as num?)?.toDouble() ?? 0,
    isActive: j['is_active'] == true,
    isFollowed: j['is_followed'] == true,
    activeCheckinsCount: parseInt(j['active_checkins_count']),
    lastCheckinAt: parseDateOrNull(j['last_checkin_at']),
    distance: (j['distance'] as num?)?.toDouble(),
  );

  /// Time until the place goes dark if nobody else checks in; null when it is
  /// not live.
  Duration? get liveLeft {
    final t = lastCheckinAt;
    return !isActive || t == null ? null : liveLeftSince(t);
  }
}
