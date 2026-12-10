import '../../models.dart';
import 'package:dio/dio.dart';

import '../auth_service.dart';
import 'api_client.dart';

class UsersApi {
  const UsersApi(this._api, this._onAccountGone);

  final ApiClient _api;
  final Future<void> Function() _onAccountGone;

  Future<User> getMyProfile() async {
    try {
      final j = await _api.get('/api/me');
      return User.fromJson(ApiClient.asMap(j));
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        await _onAccountGone();
        throw const SessionExpiredException();
      }
      rethrow;
    }
  }

  Future<PublicProfile> getPublicProfile(String username) async {
    final j = await _api.get('/api/users/$username');
    return PublicProfile.fromJson(ApiClient.asMap(j));
  }

  /// Username prefix search for the friends screen.
  Future<List<FeedUser>> searchUsers(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final j = await _api.get(
      '/api/users?q=${Uri.encodeQueryComponent(query)}',
      cancelToken: cancelToken,
    );
    final m = ApiClient.asMap(j);
    return (m['users'] as List? ?? const [])
        .map((e) => FeedUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> updatePrivacy(PrivacyMode mode) =>
      _api.patch('/api/me/privacy', {'privacy_mode': mode.raw});

  Future<bool> updateRankingOptIn(bool optIn) async {
    final j = await _api.patch('/api/me/ranking', {'ranking_opt_in': optIn});
    return ApiClient.asMap(j)['ranking_opt_in'] == true;
  }

  Future<void> sendFriendRequest(String userId) =>
      _api.post('/api/users/$userId/friend-request');

  Future<void> acceptFriendRequest(String userId) =>
      _api.post('/api/friend-requests/$userId/accept');

  Future<void> rejectFriendRequest(String userId) =>
      _api.post('/api/friend-requests/$userId/reject');

  Future<void> removeFriend(String userId) =>
      _api.delete('/api/users/$userId/friend');

  Future<List<FeedUser>> getFriends() async {
    final j = await _api.get('/api/me/friends');
    final m = ApiClient.asMap(j);
    return (m['friends'] as List? ?? const [])
        .map((e) => FeedUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<FeedUser>> getIncomingRequests() async {
    final j = await _api.get('/api/friend-requests/incoming');
    final m = ApiClient.asMap(j);
    return (m['requests'] as List? ?? const []).map((e) {
      final raw = e as Map<String, dynamic>;
      return FeedUser.fromJson(
        ((raw['user'] as Map?) ?? raw).cast<String, dynamic>(),
      );
    }).toList();
  }

  /// The caller's position in the friends ranking, or null when they have none.
  /// The API sends `user_rank` as an entry object (`{rank, ...}`), not a bare
  /// number; unexpected shapes degrade to null instead of throwing.
  Future<int?> getFriendsRanking() async {
    final j = ApiClient.asMap(await _api.get('/api/rankings/friends'));
    final raw = j['user_rank'];
    return raw is Map ? (raw['rank'] as num?)?.toInt() : null;
  }

  Future<void> createReport({
    required String targetType,
    required String targetId,
    required String reason,
    String? comment,
  }) => _api.post('/api/reports', {
    'target_type': targetType,
    'target_id': targetId,
    'reason': reason,
    'comment': ?comment,
  });

  Future<void> blockUser(String userId) =>
      _api.post('/api/users/$userId/block');

  Future<void> unblockUser(String userId) =>
      _api.delete('/api/users/$userId/block');
}
