import 'enums.dart';

// ─── PointsBreakdown (confirm response) ──────────────────────────────────────
class PointsBreakdown {
  final int base;
  final double multiplier;
  final int weeklyBonus;
  final int planBonus;
  final int total;

  const PointsBreakdown({
    required this.base,
    required this.multiplier,
    required this.weeklyBonus,
    required this.planBonus,
    required this.total,
  });

  factory PointsBreakdown.fromJson(Map<String, dynamic> j) => PointsBreakdown(
    base: parseInt(j['base']),
    multiplier: (j['multiplier'] as num?)?.toDouble() ?? 1.0,
    weeklyBonus: parseInt(j['weekly_bonus']),
    planBonus: parseInt(j['plan_bonus']),
    total: parseInt(j['total']),
  );
}

// ─── CheckInInitiation (POST .../checkin/initiate response) ──────────────────
class CheckInInitiation {
  final String checkinNonce;
  final String photoKey;
  final String uploadUrl;

  const CheckInInitiation({
    required this.checkinNonce,
    required this.photoKey,
    required this.uploadUrl,
  });

  factory CheckInInitiation.fromJson(Map<String, dynamic> j) =>
      CheckInInitiation(
        checkinNonce: (j['checkin_nonce'] ?? '').toString(),
        photoKey: (j['photo_key'] ?? '').toString(),
        uploadUrl: (j['upload_url'] ?? '').toString(),
      );
}
