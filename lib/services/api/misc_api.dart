import '../../models.dart';
import 'api_client.dart';

class MiscApi {
  const MiscApi(this._api);

  final ApiClient _api;

  Future<RankingResponse> getGlobalRanking() async {
    final j = await _api.get('/api/rankings/global');
    return RankingResponse.fromJson(ApiClient.asMap(j));
  }

  Future<RankingResponse> getFriendsRanking() async {
    final j = await _api.get('/api/rankings/friends');
    return RankingResponse.fromJson(ApiClient.asMap(j));
  }

  Future<Report> createReport(CreateReportRequest request) async {
    final j = await _api.post('/api/reports', request.toJson());
    return Report.fromJson(ApiClient.asMap(j));
  }
}
