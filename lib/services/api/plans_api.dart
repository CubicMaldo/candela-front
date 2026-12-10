import 'package:dio/dio.dart';

import '../../models.dart';
import 'api_client.dart';

class PlansApi {
  const PlansApi(this._api);

  final ApiClient _api;

  /// Proposes a plan. [targetUserId] is required only for
  /// [PlanVisibility.invite]; open (public/friends) plans leave it null.
  Future<Plan> createPlan({
    String? targetUserId,
    required String placeId,
    required String message,
    required int deadlineHours,
    PlanVisibility visibility = PlanVisibility.invite,
  }) async {
    final j = await _api.post('/api/plans', {
      'target_user_id': ?targetUserId,
      'place_id': placeId,
      'message': message,
      'deadline_hours': deadlineHours,
      'visibility': visibility.raw,
    });
    return Plan.fromJson(ApiClient.asMap(j));
  }

  /// Joins an open plan as a participant.
  Future<Plan> joinPlan(String planId) async {
    final j = await _api.post('/api/plans/$planId/join');
    return Plan.fromJson(ApiClient.asMap(j));
  }

  /// Open plans near (lat, lon) the user can join — for the map.
  Future<List<OpenPlan>> discoverOpenPlans({
    required double lat,
    required double lon,
    CancelToken? cancelToken,
  }) async {
    final j = await _api.get(
      '/api/plans/discover?lat=$lat&lon=$lon',
      cancelToken: cancelToken,
    );
    final m = ApiClient.asMap(j);
    return (m['plans'] as List? ?? const [])
        .map((e) => OpenPlan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Plan>> getIncomingPlans() async {
    final j = await _api.get('/api/plans/incoming');
    final m = ApiClient.asMap(j);
    return (m['plans'] as List? ?? const [])
        .map((e) => Plan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Plan>> getOutgoingPlans() async {
    final j = await _api.get('/api/plans/outgoing');
    final m = ApiClient.asMap(j);
    return (m['plans'] as List? ?? const [])
        .map((e) => Plan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Plan> getPlanById(String planId) async {
    final j = await _api.get('/api/plans/$planId');
    return Plan.fromJson(ApiClient.asMap(j));
  }

  Future<Plan> acceptPlan(String planId) async {
    final j = await _api.post('/api/plans/$planId/accept');
    return Plan.fromJson(ApiClient.asMap(j));
  }

  // Both respond 204 No Content — nothing to parse.
  Future<void> declinePlan(String planId) =>
      _api.post('/api/plans/$planId/decline');

  Future<void> cancelPlan(String planId) => _api.delete('/api/plans/$planId');
}
