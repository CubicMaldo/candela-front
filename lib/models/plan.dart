import 'checkin.dart';
import 'enums.dart';

// ─── Plans ────────────────────────────────────────────────────────────────────
class Plan {
  final String planId;
  final PlanStatus status;
  final PlanVisibility visibility;
  final String message;
  final int deadlineHours;
  final DateTime deadlineAt;
  final FeedUser creator;

  /// The invited friend — null for open (public/friends) plans, which have no
  /// single invitee.
  final FeedUser? target;
  final FeedPlace place;

  /// Number of people going (joined + completed participants), including the
  /// creator.
  final int participantCount;

  const Plan({
    required this.planId,
    required this.status,
    required this.visibility,
    required this.message,
    required this.deadlineHours,
    required this.deadlineAt,
    required this.creator,
    this.target,
    required this.place,
    required this.participantCount,
  });

  bool get isOpen => visibility != PlanVisibility.invite;

  factory Plan.fromJson(Map<String, dynamic> j) {
    final targetJson = (j['target'] as Map?)?.cast<String, dynamic>();
    return Plan(
      planId: (j['plan_id'] ?? '').toString(),
      status: PlanStatus.from(j['status']),
      visibility: PlanVisibility.from(j['visibility']),
      message: (j['message'] ?? '').toString(),
      deadlineHours: parseInt(j['deadline_hours']),
      deadlineAt: parseDate(j['deadline_at']),
      creator: FeedUser.fromJson(
        (j['creator'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      target: targetJson == null ? null : FeedUser.fromJson(targetJson),
      place: FeedPlace.fromJson(
        (j['place'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      participantCount: parseInt(j['participant_count']),
    );
  }

  /// Still running: pending or accepted, so the mecha keeps burning.
  bool get isLive =>
      status == PlanStatus.pending || status == PlanStatus.accepted;

  Duration get timeLeft {
    final diff = deadlineAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}

// ─── OpenPlan (map discovery — GET /api/plans/discover) ──────────────────────
/// An open plan the viewer can join, positioned on the map by its place
/// coordinates.
class OpenPlan {
  final String planId;
  final PlanVisibility visibility;
  final String message;
  final int deadlineHours;
  final DateTime deadlineAt;
  final FeedUser creator;
  final String placeId;
  final String placeName;
  final double lat;
  final double lon;
  final int participantCount;

  /// True when the viewer created this plan. The discover endpoint never
  /// returns own plans; this is set client-side when merging outgoing plans
  /// into the map pins.
  final bool isMine;

  const OpenPlan({
    required this.planId,
    required this.visibility,
    required this.message,
    required this.deadlineHours,
    required this.deadlineAt,
    required this.creator,
    required this.placeId,
    required this.placeName,
    required this.lat,
    required this.lon,
    required this.participantCount,
    this.isMine = false,
  });

  factory OpenPlan.fromJson(Map<String, dynamic> j) {
    final place = (j['place'] as Map?)?.cast<String, dynamic>() ?? const {};
    return OpenPlan(
      planId: (j['plan_id'] ?? '').toString(),
      visibility: PlanVisibility.from(j['visibility']),
      message: (j['message'] ?? '').toString(),
      deadlineHours: parseInt(j['deadline_hours']),
      deadlineAt: parseDate(j['deadline_at']),
      creator: FeedUser.fromJson(
        (j['creator'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      placeId: (place['place_id'] ?? '').toString(),
      placeName: (place['name'] ?? '').toString(),
      lat: (place['lat'] as num?)?.toDouble() ?? 0,
      lon: (place['lon'] as num?)?.toDouble() ?? 0,
      participantCount: parseInt(j['participant_count']),
    );
  }

  Duration get timeLeft {
    final diff = deadlineAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}
