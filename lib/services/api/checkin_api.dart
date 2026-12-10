import '../../models.dart';
import 'api_client.dart';

class CheckInApi {
  const CheckInApi(this._api);

  final ApiClient _api;

  Future<CheckInInitiation> initiateCheckIn({
    required String placeId,
    required double lat,
    required double lon,
  }) async {
    final j = await _api.post('/api/places/$placeId/checkin/initiate', {
      'lat': lat,
      'lon': lon,
    });
    return CheckInInitiation.fromJson(ApiClient.asMap(j));
  }

  Future<PointsBreakdown> confirmCheckIn({
    required String placeId,
    required String checkinNonce,
    required String photoKey,
    DateTime? capturedAt,
    bool photoIsPermanent = false,
  }) async {
    final payload = <String, dynamic>{
      'checkin_nonce': checkinNonce,
      'photo_key': photoKey,
      'photo_is_permanent': photoIsPermanent,
    };
    if (capturedAt != null) {
      payload['exif_timestamp'] = capturedAt.toUtc().toIso8601String();
    }
    final j = await _api.post('/api/places/$placeId/checkin/confirm', payload);
    final breakdown = ApiClient.asMap(j)['points_breakdown'];
    return PointsBreakdown.fromJson(
      breakdown is Map ? breakdown.cast<String, dynamic>() : const {},
    );
  }

  Future<bool> setPhotoPermanent(String checkinId, bool permanent) async {
    final j = await _api.patch('/api/checkins/$checkinId/permanent', {
      'permanent': permanent,
    });
    return ApiClient.asMap(j)['photo_is_permanent'] == true;
  }

  Future<List<MyCheckIn>> getMyCheckIns({int limit = 20}) async {
    final j = await _api.get('/api/me/check-ins?limit=$limit');
    final m = ApiClient.asMap(j);
    return (m['check_ins'] as List? ?? const [])
        .map((e) => MyCheckIn.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
