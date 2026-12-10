import 'enums.dart';

// ─── User (own profile — GET /api/me) ────────────────────────────────────────
class User {
  final String userId;
  final String username;
  final int age;
  final bool isProtected;
  final PrivacyMode privacyMode;
  final int pointsTotal;
  final int pointsSeason;
  final BadgeLevel badgeLevel;
  final int streakWeeksCurrent;
  final int streakWeekCheckins;
  final bool rankingOptIn;
  final int checkInCount;
  final int friendsCount;
  final int completedPlansCount;

  const User({
    required this.userId,
    required this.username,
    this.age = 0,
    this.isProtected = false,
    required this.privacyMode,
    required this.pointsTotal,
    required this.pointsSeason,
    required this.badgeLevel,
    required this.streakWeeksCurrent,
    required this.streakWeekCheckins,
    required this.rankingOptIn,
    required this.checkInCount,
    required this.friendsCount,
    required this.completedPlansCount,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
    userId: (j['user_id'] ?? '').toString(),
    username: (j['username'] ?? '').toString(),
    age: parseInt(j['age']),
    isProtected: j['is_protected'] == true,
    privacyMode: PrivacyMode.from(j['privacy_mode']),
    pointsTotal: parseInt(j['points_total']),
    pointsSeason: parseInt(j['points_season']),
    badgeLevel: BadgeLevel.from(j['badge_level']),
    streakWeeksCurrent: parseInt(j['streak_weeks_current']),
    streakWeekCheckins: parseInt(j['streak_week_checkins']),
    rankingOptIn: j['ranking_opt_in'] == true,
    checkInCount: parseInt(j['check_in_count']),
    friendsCount: parseInt(j['friends_count']),
    completedPlansCount: parseInt(j['completed_plans_count']),
  );
}

// ─── PublicProfile (GET /api/users/:username) ────────────────────────────────
class PublicProfile {
  final String userId;
  final String username;
  final BadgeLevel badgeLevel;
  final int? pointsTotal;
  final int streakWeeksCurrent;
  final int checkInCount;

  const PublicProfile({
    required this.userId,
    required this.username,
    required this.badgeLevel,
    this.pointsTotal,
    required this.streakWeeksCurrent,
    required this.checkInCount,
  });

  factory PublicProfile.fromJson(Map<String, dynamic> j) => PublicProfile(
    userId: (j['user_id'] ?? '').toString(),
    username: (j['username'] ?? '').toString(),
    badgeLevel: BadgeLevel.from(j['badge_level']),
    pointsTotal: (j['points_total'] as num?)?.toInt(),
    streakWeeksCurrent: parseInt(j['streak_weeks_current']),
    checkInCount: parseInt(j['check_in_count']),
  );
}
