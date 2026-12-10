import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../services/api/api_client.dart';
import '../services/api/auth_api.dart';
import '../services/api/checkin_api.dart';
import '../services/api/feed_api.dart';
import '../services/api/misc_api.dart';
import '../services/api/places_api.dart';
import '../services/api/plans_api.dart';
import '../services/api/users_api.dart';
import '../services/auth_service.dart';
import 'auth_provider.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => const TokenStorage(),
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: apiTimeout,
      receiveTimeout: apiTimeout,
      contentType: Headers.jsonContentType,
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      dio,
      ref.watch(tokenStorageProvider),
      () => ref.read(authProvider.notifier).expireSession(),
    ),
  );
  return dio;
});

/// Presigned S3/MinIO uploads: no base URL and no [AuthInterceptor], since an
/// extra `Authorization` header breaks the URL's signature.
final uploadDioProvider = Provider<Dio>((ref) => Dio());

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(dioProvider)),
);

final authApiProvider = Provider<AuthApi>(
  (ref) =>
      AuthApi(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)),
);

final placesApiProvider = Provider<PlacesApi>(
  (ref) => PlacesApi(ref.watch(apiClientProvider)),
);

final plansApiProvider = Provider<PlansApi>(
  (ref) => PlansApi(ref.watch(apiClientProvider)),
);

final feedApiProvider = Provider<FeedApi>(
  (ref) => FeedApi(ref.watch(apiClientProvider)),
);

final usersApiProvider = Provider<UsersApi>(
  (ref) => UsersApi(
    ref.watch(apiClientProvider),
    () => ref.read(authProvider.notifier).expireSession(),
  ),
);

final checkInApiProvider = Provider<CheckInApi>(
  (ref) => CheckInApi(ref.watch(apiClientProvider)),
);

final miscApiProvider = Provider<MiscApi>(
  (ref) => MiscApi(ref.watch(apiClientProvider)),
);
