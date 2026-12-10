import 'package:dio/dio.dart';

import '../../models.dart';
import 'api_client.dart';

class PlacesApi {
  const PlacesApi(this._api);

  final ApiClient _api;

  Future<List<Place>> getNearbyPlaces({
    required double lat,
    required double lon,
    CancelToken? cancelToken,
  }) async {
    final j = await _api.get(
      '/api/places/nearby?lat=$lat&lon=$lon',
      cancelToken: cancelToken,
    );
    final list = j is List
        ? j
        : (ApiClient.asMap(j)['data'] as List? ?? const []);
    return list.map((e) => Place.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Place> getPlaceDetail(String placeId) async {
    final j = await _api.get('/api/places/$placeId');
    return Place.fromJson(ApiClient.asMap(j));
  }

  Future<(bool, int)> followPlace(String placeId) async {
    final j = await _api.post('/api/places/$placeId/follow');
    final m = ApiClient.asMap(j);
    return (m['following'] == true, ApiClient.intOf(m['follower_count']));
  }

  Future<(bool, int)> unfollowPlace(String placeId) async {
    final j = await _api.delete('/api/places/$placeId/follow');
    final m = ApiClient.asMap(j);
    return (m['following'] == true, ApiClient.intOf(m['follower_count']));
  }
}
