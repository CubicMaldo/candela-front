import 'dart:convert';

import 'package:dio/dio.dart';

import '../auth_service.dart';

class SessionExpiredException implements Exception {
  const SessionExpiredException();
  @override
  String toString() => 'Session expired';
}

const _accountGone = ApiException(
  message: 'Tu cuenta ha sido eliminada.',
  statusCode: 401,
);

Object? _decode(Object? data) {
  if (data is! String) return data;
  if (data.isEmpty) return null;
  try {
    return jsonDecode(data);
  } on FormatException {
    return data;
  }
}

String? _serverError(Object? data) {
  final decoded = _decode(data);
  return decoded is Map ? decoded['error'] as String? : null;
}

ApiException apiExceptionFor(int statusCode, Object? data) => ApiException(
  message:
      _serverError(data) ??
      switch (statusCode) {
        0 =>
          'No pudimos conectar con Candela. Revisa tu conexión a internet o intenta de nuevo.',
        401 => 'Correo o contraseña incorrectos.',
        403 =>
          'Tu cuenta está suspendida. Escríbenos si crees que es un error.',
        404 => 'Usuario no encontrado.',
        422 =>
          'No fue posible completar la solicitud. Verifica los datos ingresados.',
        _ => 'Algo salió mal. Inténtalo de nuevo en un momento.',
      },
  statusCode: statusCode,
);

/// Attaches the access token and recovers from expired ones.
///
/// Being a [QueuedInterceptor], concurrent 401s are handled one at a time: the
/// first rotates the refresh token and the rest see the new access token in
/// storage and retry with it, so a single refresh token is spent. Retries and
/// refreshes go through an interceptor-free [Dio]; a retry routed back through
/// this queue would wait on the handler that issued it.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor(this._dio, this._storage, this._onSessionExpired);

  final Dio _dio;
  final TokenStorage _storage;
  final Future<void> Function() _onSessionExpired;

  static bool _authed(RequestOptions o) => o.extra['auth'] != false;

  Dio _bare() => Dio(_dio.options)..httpClientAdapter = _dio.httpClientAdapter;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_authed(options)) return handler.next(options);
    final token = await _storage.get();
    if (token == null || token.isEmpty) {
      await _endSession();
      return handler.reject(_fail(options, const SessionExpiredException()));
    }
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        !_authed(options) ||
        options.extra['_retried'] == true) {
      return handler.next(err);
    }
    if (_isAccountGone(err.response?.data)) {
      return handler.reject(await _sessionOver(options, err.response?.data));
    }

    final current = await _storage.get();
    final rotatedMeanwhile =
        current != null &&
        current.isNotEmpty &&
        options.headers['Authorization'] != 'Bearer $current';
    final token = rotatedMeanwhile ? current : await _refresh();
    if (token == null) {
      return handler.reject(await _sessionOver(options, null));
    }

    try {
      handler.resolve(
        await _bare().fetch<Object?>(
          options.copyWith(
            headers: {...options.headers, 'Authorization': 'Bearer $token'},
            extra: {...options.extra, '_retried': true},
          ),
        ),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        return handler.reject(await _sessionOver(options, e.response?.data));
      }
      handler.next(e);
    }
  }

  Future<String?> _refresh() async {
    final refreshToken = await _storage.getRefresh();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final res = await _bare().post<Object?>(
        '/api/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final session = AuthResult.fromJson(ApiClient.asMap(_decode(res.data)));
      await _storage.saveSession(session);
      return session.token;
    } catch (_) {
      return null;
    }
  }

  static bool _isAccountGone(Object? data) =>
      _serverError(data)?.contains('account no longer active') ?? false;

  Future<DioException> _sessionOver(
    RequestOptions options,
    Object? data,
  ) async {
    await _endSession();
    return _fail(
      options,
      _isAccountGone(data) ? _accountGone : const SessionExpiredException(),
    );
  }

  Future<void> _endSession() async {
    await _storage.clear();
    await _onSessionExpired();
  }

  static DioException _fail(RequestOptions options, Object error) =>
      DioException(requestOptions: options, error: error);
}

class ApiClient {
  const ApiClient(this._dio);

  final Dio _dio;

  /// Rewrites MinIO presigned URLs so the Android emulator can reach them
  /// (localhost:9000 / minio:9000 → 10.0.2.2:9000).
  static String sanitizeUploadUrl(String url) => url
      .replaceAll('localhost:9000', '10.0.2.2:9000')
      .replaceAll('minio:9000', '10.0.2.2:9000');

  Future<dynamic> get(
    String path, {
    bool auth = true,
    CancelToken? cancelToken,
  }) => _send('GET', path, auth: auth, cancelToken: cancelToken);

  Future<dynamic> post(
    String path, [
    Map<String, dynamic>? data,
    bool auth = true,
  ]) => _send('POST', path, data: data, auth: auth);

  Future<dynamic> patch(String path, [Map<String, dynamic>? data]) =>
      _send('PATCH', path, data: data);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Object? data,
    bool auth = true,
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _dio.request<Object?>(
        path,
        data: data,
        cancelToken: cancelToken,
        options: Options(method: method, extra: {'auth': auth}),
      );
      return _decode(res.data);
    } on DioException catch (e) {
      final error = e.error;
      if (error is ApiException) throw error;
      if (error is SessionExpiredException) throw error;
      if (e.type == DioExceptionType.cancel) rethrow;
      throw apiExceptionFor(e.response?.statusCode ?? 0, e.response?.data);
    }
  }

  static Map<String, dynamic> asMap(dynamic j) =>
      (j as Map).cast<String, dynamic>();

  static int intOf(Object? v) => (v as num?)?.toInt() ?? 0;
}
