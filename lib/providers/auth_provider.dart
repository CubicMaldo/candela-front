import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_service.dart';
import 'invalidation.dart';
import 'network_providers.dart';

enum AuthStatus { loading, authenticated, unauthenticated }

class AuthNotifier extends AsyncNotifier<AuthStatus> {
  Future<void>? _expiring;
  bool _expired = false;

  /// Whether the last exit to [AuthStatus.unauthenticated] was a session the
  /// server rejected, as opposed to the user signing out.
  bool get sessionExpired => _expired;

  @override
  Future<AuthStatus> build() async {
    final token = await ref.read(tokenStorageProvider).get();
    return token == null || token.isEmpty
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
  }

  Future<void> setAuthenticated(AuthResult result) async {
    await ref.read(tokenStorageProvider).saveSession(result);
    _expired = false;
    state = const AsyncData(AuthStatus.authenticated);
  }

  Future<void> signOut() async {
    await ref.read(authApiProvider).logout();
    _expired = false;
    state = const AsyncData(AuthStatus.unauthenticated);
    invalidateAllUserData(ref.invalidate);
  }

  Future<void> expireSession() =>
      _expiring ??= _expire().whenComplete(() => _expiring = null);

  Future<void> _expire() async {
    await ref.read(tokenStorageProvider).clear();
    if (state.value == AuthStatus.unauthenticated) return;
    _expired = true;
    state = const AsyncData(AuthStatus.unauthenticated);
    invalidateAllUserData(ref.invalidate);
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthStatus>(
  AuthNotifier.new,
);

/// Pings `go_router`'s `refreshListenable` on every auth transition so its
/// redirects re-run, e.g. when a request expires the session mid-screen.
final routerRefreshProvider = Provider<Listenable>((ref) {
  final notifier = ValueNotifier(AuthStatus.loading);
  ref.listen(
    authProvider,
    (_, next) => notifier.value = next.value ?? AuthStatus.loading,
    fireImmediately: true,
  );
  ref.onDispose(notifier.dispose);
  return notifier;
});
