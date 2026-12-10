@Tags(['live'])
library;

/// Exercises the real [ApiClient] session handling against a running API.
///
/// Unlike the rest of the suite this talks to a live server, so it is tagged
/// `live` and skipped unless one is reachable. Run it with:
///
///   flutter test --dart-define=API_BASE_URL=http://localhost:8080 \
///     test/live_session_test.dart
///
/// It is the only place the transparent-refresh path is covered end to end:
/// a mocked 401 proves the branch is wired, but only a real expired JWT proves
/// the server agrees the token is dead and that the stored refresh token can
/// revive the session.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';

import 'package:candela_front/config.dart';
import 'package:candela_front/providers/auth_provider.dart';
import 'package:candela_front/providers/network_providers.dart';
import 'package:candela_front/services/api/api_client.dart';
import 'package:candela_front/services/auth_service.dart';

const _email = 'ana.garcia@example.com';
const _password = 'password123';

/// Raw client for calls that must bypass the app's session handling.
final _raw = Dio(
  BaseOptions(
    baseUrl: apiBaseUrl,
    connectTimeout: const Duration(seconds: 3),
    validateStatus: (_) => true,
  ),
);

Future<bool> _serverIsUp() async {
  try {
    return (await _raw.get<Object?>('/health')).statusCode == 200;
  } on DioException {
    return false;
  }
}

/// Seconds the access token lives, as the server itself reports it.
Future<int> _accessTokenTtl() async {
  final res = await _raw.post<Map<String, dynamic>>(
    '/api/auth/login',
    data: {'email': _email, 'password': _password},
  );
  return (res.data!['expires_in'] as num).toInt();
}

Future<AuthResult> _signIn(ProviderContainer container) async {
  final result = await container
      .read(authApiProvider)
      .login(email: _email, password: _password);
  await container.read(tokenStorageProvider).saveSession(result);
  expect(await container.read(authProvider.future), AuthStatus.authenticated);
  return result;
}

bool _loggedOut(ProviderContainer container) =>
    container.read(authProvider.notifier).sessionExpired;

void main() {
  // The binding is needed for the secure-storage platform channel, but it also
  // installs an HttpOverrides that answers every request with 400 and never
  // touches the network. Clearing it restores real sockets, which is the whole
  // point of this suite.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  // In-memory stand-in for flutter_secure_storage's platform channel.
  final secureStore = <String, String>{};
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const storage = TokenStorage();

  setUpAll(() async {
    if (!await _serverIsUp()) {
      throw StateError(
        'No API reachable at $apiBaseUrl. Start the stack and pass '
        '--dart-define=API_BASE_URL=http://localhost:8080',
      );
    }
  });

  setUp(() {
    secureStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async {
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
          switch (call.method) {
            case 'write':
              secureStore[args['key'] as String] = args['value'] as String;
              return null;
            case 'read':
              return secureStore[args['key'] as String];
            case 'delete':
              secureStore.remove(args['key'] as String);
              return null;
            case 'readAll':
              return secureStore;
            case 'deleteAll':
              secureStore.clear();
              return null;
            case 'containsKey':
              return secureStore.containsKey(args['key'] as String);
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
  });

  test('login stores both tokens', () async {
    final container = ProviderContainer.test();
    final result = await _signIn(container);

    expect(result.token, isNotEmpty);
    expect(result.refreshToken, isNotEmpty);
    expect(await storage.get(), result.token);
    expect(await storage.getRefresh(), result.refreshToken);

    final me = await container.read(usersApiProvider).getMyProfile();
    expect(me.username, 'ana_garcia');
  });

  test(
    'an expired access token is refreshed transparently',
    () async {
      final ttl = await _accessTokenTtl();
      if (ttl > 120) {
        markTestSkipped(
          'access token lives ${ttl}s; waiting it out is impractical. '
          'Shorten accessTokenTTL to exercise this.',
        );
        return;
      }

      final container = ProviderContainer.test();
      final result = await _signIn(container);
      final users = container.read(usersApiProvider);

      // Works right away.
      expect((await users.getMyProfile()).username, 'ana_garcia');

      // Let the access token actually die on the server.
      await Future<void>.delayed(Duration(seconds: ttl + 5));

      // The server now rejects the stored access token outright...
      final rejected = await _raw.get<Object?>(
        '/api/me',
        options: Options(headers: {'Authorization': 'Bearer ${result.token}'}),
      );
      expect(
        rejected.statusCode,
        401,
        reason:
            'the token must really be expired for this test to mean anything',
      );

      // ...yet the client recovers without the caller noticing.
      final profile = await users.getMyProfile();
      expect(profile.username, 'ana_garcia');
      expect(
        _loggedOut(container),
        isFalse,
        reason: 'the user must not be kicked out',
      );

      // The pair was rotated and persisted.
      expect(await storage.get(), isNot(result.token));
      expect(await storage.getRefresh(), isNot(result.refreshToken));
      expect(await storage.get(), isNotNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'parallel calls after expiry spend only one refresh token',
    () async {
      final ttl = await _accessTokenTtl();
      if (ttl > 120) {
        markTestSkipped('access token lives ${ttl}s; impractical to wait out.');
        return;
      }

      final container = ProviderContainer.test();
      final result = await _signIn(container);
      final users = container.read(usersApiProvider);

      await Future<void>.delayed(Duration(seconds: ttl + 5));

      // Three screens refreshing at once is the ordinary case on app resume.
      // Refresh tokens rotate on use, so without serialising the 401 handling
      // two of these would spend already-consumed tokens and end the session.
      final results = await Future.wait<Object>([
        users.getMyProfile(),
        container.read(feedApiProvider).getFeed(),
        users.getFriends(),
      ]);

      expect(results, hasLength(3));
      expect(
        _loggedOut(container),
        isFalse,
        reason: 'concurrent refresh must not log out',
      );
      expect(await storage.getRefresh(), isNot(result.refreshToken));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('a revoked refresh token ends the session cleanly', () async {
    final container = ProviderContainer.test();
    final result = await _signIn(container);

    // Server-side logout revokes the refresh token; the access token is left
    // in place so the next call still presents a credential the server refuses.
    await _raw.post<Object?>(
      '/api/auth/logout',
      data: {'refresh_token': result.refreshToken},
    );
    await storage.save('not-a-valid-jwt', refreshToken: result.refreshToken);

    await expectLater(
      container.read(usersApiProvider).getMyProfile(),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(_loggedOut(container), isTrue);
    expect(container.read(authProvider).value, AuthStatus.unauthenticated);
    expect(await storage.get(), isNull);
    expect(await storage.getRefresh(), isNull);
  });

  test(
    'logout revokes the token server-side',
    () async {
      final container = ProviderContainer.test();
      final result = await _signIn(container);

      await container.read(authApiProvider).logout();

      expect(await storage.get(), isNull);
      expect(await storage.getRefresh(), isNull);

      final replay = await _raw.post<Object?>(
        '/api/auth/refresh',
        data: {'refresh_token': result.refreshToken},
      );
      expect(
        replay.statusCode,
        401,
        reason: 'logout must revoke on the server, not just locally',
      );
    },
    skip: Platform.environment['CI'] == 'true',
  );
}
