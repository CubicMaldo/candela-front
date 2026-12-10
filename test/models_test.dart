import 'package:flutter_test/flutter_test.dart';
import 'package:candela_front/models.dart';

void main() {
  group('Enum parsing', () {
    test('BadgeLevel.from matches the Spanish label', () {
      expect(BadgeLevel.from('Leyenda'), BadgeLevel.legend);
      expect(BadgeLevel.from('Parroquiano'), BadgeLevel.regular);
    });

    test('BadgeLevel.from falls back to newcomer on unknown/null', () {
      expect(BadgeLevel.from('???'), BadgeLevel.newcomer);
      expect(BadgeLevel.from(null), BadgeLevel.newcomer);
      expect(BadgeLevel.from(42), BadgeLevel.newcomer);
    });

    test('PrivacyMode.from is case-insensitive and defaults to friends', () {
      expect(PrivacyMode.from('public'), PrivacyMode.public);
      expect(PrivacyMode.from('PRIVATE'), PrivacyMode.private);
      expect(PrivacyMode.from(null), PrivacyMode.friends);
      expect(PrivacyMode.from('nope'), PrivacyMode.friends);
    });

    test('PlanStatus.from parses raw values and defaults to pending', () {
      expect(PlanStatus.from('CONCRETADO'), PlanStatus.completed);
      expect(PlanStatus.from('declinado'), PlanStatus.declined);
      expect(PlanStatus.from(null), PlanStatus.pending);
    });
  });

  group('User.fromJson', () {
    test('maps every field from a complete payload', () {
      final user = User.fromJson({
        'user_id': 'u1',
        'email': 'a@b.com',
        'username': 'lucho',
        'privacy_mode': 'PUBLIC',
        'account_status': 'ACTIVE',
        'points_total': 120,
        'points_season': 30,
        'badge_level': 'Callejero',
        'streak_weeks_current': 3,
        'streak_weeks_max': 5,
        'streak_week_checkins': 2,
        'ranking_opt_in': true,
        'check_in_count': 17,
        'friends_count': 8,
        'completed_plans_count': 4,
        'created_at': '2026-01-02T03:04:05Z',
        'updated_at': '2026-06-01T00:00:00Z',
      });

      expect(user.userId, 'u1');
      expect(user.username, 'lucho');
      expect(user.privacyMode, PrivacyMode.public);
      expect(user.pointsTotal, 120);
      expect(user.badgeLevel, BadgeLevel.streetwise);
      expect(user.rankingOptIn, isTrue);
      expect(user.checkInCount, 17);
    });

    test('is resilient to a sparse payload (defaults, no throw)', () {
      final user = User.fromJson(const {});

      expect(user.userId, '');
      expect(user.username, '');
      expect(user.privacyMode, PrivacyMode.friends);
      expect(user.badgeLevel, BadgeLevel.newcomer);
      expect(user.pointsTotal, 0);
      expect(user.rankingOptIn, isFalse);
    });

    test('coerces numeric strings/doubles via _parseInt', () {
      final user = User.fromJson({'points_total': 7.0, 'friends_count': 3});
      expect(user.pointsTotal, 7);
      expect(user.friendsCount, 3);
    });
  });

  group('User parsing', () {
    test('parses age, protection, and counters from JSON', () {
      final json = {
        'user_id': 'u100',
        'username': 'maria',
        'age': 26,
        'is_protected': false,
        'privacy_mode': 'PUBLIC',
        'points_total': 350,
        'points_season': 120,
        'badge_level': 'Callejero',
        'streak_weeks_current': 4,
        'streak_week_checkins': 3,
        'ranking_opt_in': true,
        'check_in_count': 22,
        'friends_count': 15,
        'completed_plans_count': 5,
      };

      final profile = User.fromJson(json);
      expect(profile.userId, 'u100');
      expect(profile.age, 26);
      expect(profile.isProtected, isFalse);
      expect(profile.privacyMode, PrivacyMode.public);
      expect(profile.pointsTotal, 350);
      expect(profile.badgeLevel, BadgeLevel.streetwise);
    });
  });

  group('PointsBreakdown parsing', () {
    test('parses all breakdown fields from JSON', () {
      final json = {
        'total': 45,
        'base': 20,
        'multiplier': 1.5,
        'weekly_bonus': 10,
        'plan_bonus': 5,
      };
      final pb = PointsBreakdown.fromJson(json);
      expect(pb.total, 45);
      expect(pb.base, 20);
      expect(pb.multiplier, 1.5);
      expect(pb.weeklyBonus, 10);
      expect(pb.planBonus, 5);
    });

    test('handles missing or zero bonus fields', () {
      final pb = PointsBreakdown.fromJson({'total': 20, 'base': 20});
      expect(pb.multiplier, 1.0);
      expect(pb.weeklyBonus, 0);
      expect(pb.planBonus, 0);
    });
  });

  group('OpenPlan parsing', () {
    test('parses fromJson', () {
      final json = {
        'plan_id': 'plan-123',
        'visibility': 'PUBLIC',
        'message': 'Unas cervezas artesanales',
        'deadline_hours': 4,
        'deadline_at': '2026-09-16T23:00:00.000Z',
        'creator': {
          'user_id': 'u1',
          'username': 'carlos',
          'badge_level': 'Callejero',
        },
        'place': {
          'place_id': 'p1',
          'name': 'Cervecería Roma',
          'lat': 19.419,
          'lon': -99.162,
        },
        'participant_count': 3,
      };

      final plan = OpenPlan.fromJson(json);
      expect(plan.planId, 'plan-123');
      expect(plan.visibility, PlanVisibility.public);
      expect(plan.message, 'Unas cervezas artesanales');
      expect(plan.creator.username, 'carlos');
      expect(plan.placeName, 'Cervecería Roma');
      expect(plan.participantCount, 3);
    });
  });

  group('Social Plan parsing', () {
    test('parses Plan with Spanish status', () {
      final json = {
        'plan_id': 'p-99',
        'status': 'PENDIENTE',
        'visibility': 'INVITE',
        'message': 'Tarde de café',
        'deadline_hours': 3,
        'deadline_at': '2026-09-16T21:00:00.000Z',
        'creator': {
          'user_id': 'u1',
          'username': 'carlos',
          'badge_level': 'Callejero',
        },
        'place': {'place_id': 'pl-1', 'name': 'Café Central'},
        'participant_count': 1,
      };

      final plan = Plan.fromJson(json);
      expect(plan.planId, 'p-99');
      expect(plan.status, PlanStatus.pending);
      expect(plan.message, 'Tarde de café');
      expect(plan.creator.username, 'carlos');
      expect(plan.place.name, 'Café Central');
    });
  });

  group('Place parsing', () {
    test('parses Place fields including distance and live status', () {
      final json = {
        'place_id': 'p-bar-1',
        'name': 'El Candil',
        'category': 'Bar',
        'lat': 4.65,
        'lon': -74.05,
        'distance': 142.5,
        'is_active': true,
        'active_checkins_count': 8,
      };

      final place = Place.fromJson(json);
      expect(place.placeId, 'p-bar-1');
      expect(place.name, 'El Candil');
      expect(place.category, 'Bar');
      expect(place.distance, 142.5);
      expect(place.isActive, isTrue);
      expect(place.activeCheckinsCount, 8);
    });
  });
}
