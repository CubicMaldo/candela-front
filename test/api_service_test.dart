import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:candela_front/providers/auth_provider.dart';
import 'package:candela_front/providers/friends_provider.dart';
import 'package:candela_front/providers/network_providers.dart';
import 'package:candela_front/providers/profile_provider.dart';
import 'package:candela_front/services/api/api_client.dart';
import 'package:candela_front/services/auth_service.dart';

typedef _Handler = FutureOr<(int, Object?)> Function(RequestOptions req);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final _Handler _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final (status, body) = await _handler(options);
    return ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ProviderContainer _container(_Handler handler) {
  final container = ProviderContainer.test();
  container.read(dioProvider).httpClientAdapter = _FakeAdapter(handler);
  return container;
}

Future<void> _signIn(
  ProviderContainer container,
  String token, {
  String? refreshToken,
}) async {
  await container
      .read(tokenStorageProvider)
      .save(token, refreshToken: refreshToken);
  expect(await container.read(authProvider.future), AuthStatus.authenticated);
}

void _expectSessionExpired(ProviderContainer container) {
  expect(container.read(authProvider.notifier).sessionExpired, isTrue);
  expect(container.read(authProvider).value, AuthStatus.unauthenticated);
}

const _freshSession = {
  'token': 'fresh-tok',
  'refresh_token': 'refresh-2',
  'expires_in': 3600,
  'user': {'user_id': 'u1', 'username': 'lucho'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // In-memory stand-in for flutter_secure_storage's platform channel so
  // TokenStorage works in a pure unit test.
  final secureStore = <String, String>{};
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const storage = TokenStorage();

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

  group('login (unauthenticated)', () {
    test('returns an AuthResult on 200', () async {
      final container = _container((req) {
        expect(req.uri.path, '/api/auth/login');
        expect(req.headers.containsKey('Authorization'), isFalse);
        return (
          200,
          {
            'token': 'tok123',
            'user': {'user_id': 'u1', 'username': 'lucho'},
          },
        );
      });

      final result = await container
          .read(authApiProvider)
          .login(email: 'a@b.com', password: 'secret');
      expect(result.token, 'tok123');
    });

    test('throws ApiException (not session-expiry) on 401', () async {
      final container = _container((req) => (401, {'error': 'bad creds'}));

      await expectLater(
        container
            .read(authApiProvider)
            .login(email: 'a@b.com', password: 'nope'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', 'bad creds'),
        ),
      );
    });
  });

  group('getMyProfile (authenticated)', () {
    test('parses the User on 200', () async {
      final container = _container((req) {
        expect(req.headers['Authorization'], 'Bearer tok123');
        return (200, {'user_id': 'u1', 'username': 'lucho'});
      });
      await _signIn(container, 'tok123');

      final user = await container.read(usersApiProvider).getMyProfile();
      expect(user.userId, 'u1');
      expect(user.username, 'lucho');
    });

    test('on 401 clears the token and expires the session', () async {
      final container = _container((req) => (401, ''));
      await _signIn(container, 'tok123');

      await expectLater(
        container.read(usersApiProvider).getMyProfile(),
        throwsA(isA<SessionExpiredException>()),
      );
      _expectSessionExpired(container);
      expect(await storage.get(), isNull);
    });

    test(
      'on 404 (account gone) logs out via SessionExpiredException',
      () async {
        final container = _container((req) => (404, ''));
        await _signIn(container, 'tok123');

        await expectLater(
          container.read(usersApiProvider).getMyProfile(),
          throwsA(isA<SessionExpiredException>()),
        );
        _expectSessionExpired(container);
        expect(await storage.get(), isNull);
      },
    );
  });

  group('session refresh', () {
    test('a 401 refreshes the access token and retries the request', () async {
      final seen = <String>[];
      final container = _container((req) {
        seen.add('${req.method} ${req.uri.path}');

        if (req.uri.path == '/api/auth/refresh') {
          expect((req.data as Map)['refresh_token'], 'refresh-1');
          return (200, _freshSession);
        }
        // The protected endpoint only accepts the refreshed token.
        if (req.headers['Authorization'] == 'Bearer fresh-tok') {
          return (200, {'user_id': 'u1', 'username': 'lucho'});
        }
        return (401, '');
      });
      await _signIn(container, 'expired-tok', refreshToken: 'refresh-1');

      final user = await container.read(usersApiProvider).getMyProfile();

      expect(user.username, 'lucho');
      expect(
        container.read(authProvider.notifier).sessionExpired,
        isFalse,
        reason: 'the session recovered silently',
      );
      expect(container.read(authProvider).value, AuthStatus.authenticated);
      expect(seen, [
        'GET /api/me', // rejected
        'POST /api/auth/refresh', // recovered
        'GET /api/me', // retried
      ]);
      // The rotated pair replaced the old one.
      expect(await storage.get(), 'fresh-tok');
      expect(await storage.getRefresh(), 'refresh-2');
    });

    test('a rejected refresh token ends the session', () async {
      final container = _container((req) {
        if (req.uri.path == '/api/auth/refresh') {
          return (401, {'error': 'nope'});
        }
        return (401, '');
      });
      await _signIn(container, 'expired-tok', refreshToken: 'revoked');

      await expectLater(
        container.read(usersApiProvider).getMyProfile(),
        throwsA(isA<SessionExpiredException>()),
      );
      _expectSessionExpired(container);
      expect(await storage.get(), isNull);
      expect(await storage.getRefresh(), isNull);
    });

    test('concurrent 401s share a single refresh', () async {
      var refreshCalls = 0;
      final container = _container((req) {
        if (req.uri.path == '/api/auth/refresh') {
          refreshCalls++;
          return (200, _freshSession);
        }
        if (req.headers['Authorization'] == 'Bearer fresh-tok') {
          return (200, {'events': []});
        }
        return (401, '');
      });
      await _signIn(container, 'expired-tok', refreshToken: 'refresh-1');
      final feed = container.read(feedApiProvider);

      final pages = await Future.wait([
        feed.getFeed(),
        feed.getFeed(),
        feed.getFeed(),
      ]);

      // Refresh tokens rotate on use: three refreshes would spend three
      // tokens and invalidate the last two.
      expect(refreshCalls, 1);
      expect(pages, hasLength(3));
      expect(pages.map((p) => p.events), everyElement(isEmpty));
      expect(container.read(authProvider.notifier).sessionExpired, isFalse);
    });
  });

  group('feed pagination', () {
    test('uses the opaque cursor from the API, not a timestamp', () async {
      final requested = <String?>[];
      final container = _container((req) {
        requested.add(req.uri.queryParameters['cursor']);
        return (
          200,
          {
            'events': [
              {
                'checkin_id': 'c1',
                'timestamp': '2024-06-05T21:30:00Z',
                'priority_layer': 3,
                'user': {'user_id': 'u2', 'username': 'ana'},
                'place': {'place_id': 'p1', 'name': 'Bar'},
              },
            ],
            'next_cursor': 'opaque-token-2',
          },
        );
      });
      await _signIn(container, 'tok123');
      final feed = container.read(feedApiProvider);

      final first = await feed.getFeed();
      expect(first.events, hasLength(1));
      expect(first.nextCursor, 'opaque-token-2');
      expect(first.hasMore, isTrue);

      await feed.getFeed(cursor: first.nextCursor);
      expect(requested, [null, 'opaque-token-2']);
    });

    test('a null next_cursor marks the end of the feed', () async {
      final container = _container(
        (req) => (200, {'events': [], 'next_cursor': null}),
      );
      await _signIn(container, 'tok123');

      final page = await container.read(feedApiProvider).getFeed();
      expect(page.hasMore, isFalse);
      expect(page.nextCursor, isNull);
    });
  });

  group('checkin 2-phase API calls', () {
    test('initiateCheckIn returns CheckInInitiation on 201', () async {
      final container = _container((req) {
        expect(req.uri.path, '/api/places/p1/checkin/initiate');
        final body = req.data as Map;
        expect(body['lat'], 19.4);
        expect(body['lon'], -99.1);
        return (
          201,
          {
            'checkin_nonce': 'nonce-xyz',
            'photo_key': 'photos/p1_chk.jpg',
            'upload_url': 'http://localhost:9000/bucket/key',
          },
        );
      });
      await _signIn(container, 'tok123');

      final res = await container
          .read(checkInApiProvider)
          .initiateCheckIn(placeId: 'p1', lat: 19.4, lon: -99.1);
      expect(res.checkinNonce, 'nonce-xyz');
      expect(res.photoKey, 'photos/p1_chk.jpg');
      expect(res.uploadUrl, 'http://localhost:9000/bucket/key');
    });

    test('confirmCheckIn returns ConfirmCheckInResult on 200', () async {
      final container = _container((req) {
        expect(req.uri.path, '/api/places/p1/checkin/confirm');
        final body = req.data as Map;
        expect(body['checkin_nonce'], 'nonce-xyz');
        expect(body['photo_key'], 'photos/p1_chk.jpg');
        expect(body['photo_is_permanent'], true);
        return (
          200,
          {
            'checkin': {
              'checkin_id': 'c1',
              'user_id': 'u1',
              'place_id': 'p1',
              'photo_is_permanent': true,
              'gps_valid': true,
              'validation_passed': true,
              'points_awarded': 30,
              'is_first_of_day': true,
              'checked_in_at': '2026-09-16T21:00:00Z',
            },
            'points_breakdown': {
              'total': 30,
              'base': 20,
              'multiplier': 1.5,
              'weekly_bonus': 0,
              'plan_bonus': 0,
            },
            'streak': {
              'weeks_current': 2,
              'week_checkins': 1,
              'multiplier': 1.5,
            },
            'is_first_of_day': true,
          },
        );
      });
      await _signIn(container, 'tok123');

      final breakdown = await container
          .read(checkInApiProvider)
          .confirmCheckIn(
            placeId: 'p1',
            checkinNonce: 'nonce-xyz',
            photoKey: 'photos/p1_chk.jpg',
            photoIsPermanent: true,
          );
      expect(breakdown.total, 30);
      expect(breakdown.base, 20);
      expect(breakdown.multiplier, 1.5);
    });
  });

  group('getFriendsRanking user_rank parsing', () {
    test('reads user_rank when it is an entry object', () async {
      final container = _container(
        (_) => (
          200,
          {
            'rankings': [
              {
                'rank': 1,
                'user_id': 'u2',
                'username': 'carlos',
                'points_total': 860,
              },
            ],
            'total': 1,
            'user_rank': {
              'rank': 3,
              'user_id': 'u1',
              'username': 'ana',
              'badge_level': 'Parroquiano',
              'points_total': 1240,
            },
          },
        ),
      );
      await _signIn(container, 'tok123');

      expect(await container.read(usersApiProvider).getFriendsRanking(), 3);
    });

    test('a null user_rank means no position, not an error', () async {
      final container = _container(
        (_) => (
          200,
          {
            'rankings': const <Object?>[],
            'user_rank': null,
            'user_rank_reason': 'ranking_opt_in_disabled',
          },
        ),
      );
      await _signIn(container, 'tok123');

      expect(await container.read(usersApiProvider).getFriendsRanking(), isNull);
    });

    test(
      'an unexpected user_rank shape degrades to null instead of throwing',
      () async {
        final container = _container(
          (_) => (200, {'rankings': const <Object?>[], 'user_rank': 7}),
        );
        await _signIn(container, 'tok123');

        expect(
          await container.read(usersApiProvider).getFriendsRanking(),
          isNull,
        );
      },
    );
  });

  group('Reports and Blocking', () {
    test('createReport posts the expected payload to /api/reports', () async {
      Map<dynamic, dynamic>? sent;
      final container = _container((req) {
        expect(req.uri.path, '/api/reports');
        sent = req.data as Map;
        return (201, {'report_id': 'rep-1', 'status': 'PENDING'});
      });
      await _signIn(container, 'tok123');

      await container
          .read(usersApiProvider)
          .createReport(
            targetType: 'CHECKIN',
            targetId: 'chk-1',
            reason: 'INAPPROPRIATE_CONTENT',
            comment: 'Spam',
          );
      expect(sent, {
        'target_type': 'CHECKIN',
        'target_id': 'chk-1',
        'reason': 'INAPPROPRIATE_CONTENT',
        'comment': 'Spam',
      });
    });

    test('blockUser and unblockUser call respective endpoints', () async {
      final calls = <String>[];
      final container = _container((req) {
        calls.add('${req.method} ${req.uri.path}');
        return (204, '');
      });
      await _signIn(container, 'tok123');
      final users = container.read(usersApiProvider);

      await users.blockUser('u-bad');
      await users.unblockUser('u-bad');

      expect(calls, [
        'POST /api/users/u-bad/block',
        'DELETE /api/users/u-bad/block',
      ]);
    });
  });

  group('HTTP error codes and custom handling', () {
    test(
      '403 account suspended throws ApiException with Spanish message',
      () async {
        final container = _container((req) => (403, <String, Object?>{}));
        await _signIn(container, 'tok123');

        await expectLater(
          container.read(checkInApiProvider).getMyCheckIns(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 403)
                .having(
                  (e) => e.message,
                  'message',
                  contains('Tu cuenta está suspendida'),
                ),
          ),
        );
      },
    );

    test(
      '404 user/resource not found throws ApiException with Spanish message',
      () async {
        final container = _container((req) => (404, <String, Object?>{}));
        await _signIn(container, 'tok123');

        await expectLater(
          container.read(usersApiProvider).getPublicProfile('nonexistent'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 404)
                .having(
                  (e) => e.message,
                  'message',
                  contains('Usuario no encontrado'),
                ),
          ),
        );
      },
    );

    test('409 conflict returns server error message', () async {
      final container = _container(
        (req) => (409, {'error': 'Ya hiciste check-in en este lugar hoy'}),
      );
      await _signIn(container, 'tok123');

      await expectLater(
        container
            .read(checkInApiProvider)
            .initiateCheckIn(placeId: 'p1', lat: 10, lon: 10),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.message,
                'message',
                'Ya hiciste check-in en este lugar hoy',
              ),
        ),
      );
    });

    test(
      '422 validation error returns default Spanish message when empty',
      () async {
        final container = _container((req) => (422, <String, Object?>{}));
        await _signIn(container, 'tok123');

        await expectLater(
          container
              .read(checkInApiProvider)
              .initiateCheckIn(placeId: 'p1', lat: 10, lon: 10),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having(
                  (e) => e.message,
                  'message',
                  contains('No fue posible completar la solicitud'),
                ),
          ),
        );
      },
    );

    test(
      '401 account no longer active clears tokens and throws ApiException',
      () async {
        final seen = <String>[];
        final container = _container((req) {
          seen.add('${req.method} ${req.uri.path}');
          return (401, {'error': 'account no longer active'});
        });
        await _signIn(container, 'tok123', refreshToken: 'ref123');

        await expectLater(
          container.read(usersApiProvider).getMyProfile(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having(
                  (e) => e.message,
                  'message',
                  'Tu cuenta ha sido eliminada.',
                ),
          ),
        );

        expect(seen, ['GET /api/me']);
        _expectSessionExpired(container);
        expect(await storage.get(), isNull);
        expect(await storage.getRefresh(), isNull);
      },
    );
  });

  test('uploadDioProvider carries no auth and no base URL', () {
    final upload = ProviderContainer.test().read(uploadDioProvider);
    expect(upload.interceptors.whereType<AuthInterceptor>(), isEmpty);
    expect(upload.options.baseUrl, isEmpty);
  });

  group('sanitizeUploadUrl', () {
    test('rewrites localhost:9000 to 10.0.2.2:9000', () {
      const original =
          'http://localhost:9000/candela-photos/photo.jpg?token=abc';
      final sanitized = ApiClient.sanitizeUploadUrl(original);
      expect(
        sanitized,
        'http://10.0.2.2:9000/candela-photos/photo.jpg?token=abc',
      );
    });

    test('rewrites minio:9000 to 10.0.2.2:9000', () {
      const original = 'http://minio:9000/candela-photos/photo.jpg?token=xyz';
      final sanitized = ApiClient.sanitizeUploadUrl(original);
      expect(
        sanitized,
        'http://10.0.2.2:9000/candela-photos/photo.jpg?token=xyz',
      );
    });

    test('leaves external or cloud URLs unchanged', () {
      const original = 'https://s3.amazonaws.com/bucket/photo.jpg';
      final sanitized = ApiClient.sanitizeUploadUrl(original);
      expect(sanitized, original);
    });
  });

  group('Phase 1 regressions: errors and session isolation', () {
    test('connection failure yields the Spanish network error message', () async {
      final container = _container((req) {
        throw DioException(
          requestOptions: req,
          type: DioExceptionType.connectionError,
        );
      });
      await _signIn(container, 'tok-net');

      await expectLater(
        container.read(usersApiProvider).getMyProfile(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 0)
              .having(
                (e) => e.message,
                'message',
                'No pudimos conectar con Candela. Revisa tu conexión a internet o intenta de nuevo.',
              ),
        ),
      );
    });

    test('friendsProvider unwraps ParallelWaitError into ApiException', () async {
      final container = _container((req) {
        if (req.uri.path == '/api/me/friends') {
          return (500, {'error': 'servicio de amigos caído'});
        }
        return (200, {'requests': <Object?>[]});
      });
      await _signIn(container, 'tok-friends');

      await expectLater(
        container.read(friendsProvider.future),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having((e) => e.message, 'message', 'servicio de amigos caído'),
        ),
      );
    });

    test('after user A signs out, first read for user B has no data from A', () async {
      var activeUser = 'A';
      final userBCompleter = Completer<(int, Object?)>();
      final container = _container((req) {
        if (req.uri.path == '/api/auth/logout') return (200, {'ok': true});
        if (req.uri.path == '/api/me') {
          if (activeUser == 'A') {
            return (
              200,
              {
                'user_id': 'u-a',
                'username': 'alice',
                'email': 'a@candela.co',
              },
            );
          }
          return userBCompleter.future;
        }
        return (200, <String, Object?>{});
      });

      await _signIn(container, 'tok-a');
      final subA = container.listen(myProfileProvider, (_, _) {});
      final profileA = await container.read(myProfileProvider.future);
      expect(profileA.username, 'alice');

      // Sign out and unmount session A listeners (mirrors leaving HomeShell).
      subA.close();
      await container.read(authProvider.notifier).signOut();
      await container.pump();

      // Switch to user B whose /api/me response is still in flight.
      activeUser = 'B';
      await container
          .read(authProvider.notifier)
          .setAuthenticated(
            const AuthResult(token: 'tok-b', refreshToken: 'ref-b'),
          );
      final subB = container.listen(myProfileProvider, (_, _) {});
      expect(container.read(myProfileProvider).value, isNull);

      userBCompleter.complete((
        200,
        {'user_id': 'u-b', 'username': 'bob', 'email': 'b@candela.co'},
      ));
      final profileB = await container.read(myProfileProvider.future);
      expect(profileB.username, 'bob');
      subB.close();
    });
  });
}
