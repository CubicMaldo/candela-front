import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/checkin_screen.dart';
import '../app/feed_screen.dart';
import '../app/friends_screen.dart';
import '../app/history_screen.dart';
import '../app/home_shell.dart';
import '../app/map/map_screen.dart';
import '../app/place_sheet.dart';
import '../app/plans_screen.dart';
import '../app/profile_screen.dart';
import '../app/settings_screen.dart';
import '../app/user_profile_sheet.dart';
import '../app/widgets.dart' show CandelaLoader;
import '../auth/google_complete_screen.dart';
import '../auth/join_screen.dart';
import '../auth/login_screen.dart';
import '../auth/welcome_screen.dart';
import '../models.dart';
import '../providers/auth_provider.dart';
import '../theme.dart';
import 'routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

const _splash = '/splash';

/// The app's single [GoRouter]. Auth changes re-run [GoRouter.redirect]
/// through [routerRefreshProvider], so screens never navigate on sign-in or
/// sign-out themselves.
final goRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.map,
    refreshListenable: ref.watch(routerRefreshProvider),
    redirect: (context, state) =>
        _redirect(ref.read(authProvider).value, state.matchedLocation),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(navigationShell: shell),
        branches: [
          _branch(Routes.map, (_) => const MapScreen()),
          _branch(Routes.feed, (_) => const FeedScreen()),
          _branch(Routes.plans, (_) => const PlansScreen()),
          _branch(Routes.profile, (_) => const MyProfileScreen()),
        ],
      ),
      _slide(
        Routes.checkin,
        (state) => CheckInScreen(initialPlace: state.extra as Place?),
      ),
      _slide(
        Routes.place,
        (state) =>
            PlaceDetailScreen(placeId: state.pathParameters['placeId']!),
      ),
      _slide(
        Routes.plan,
        (state) => PlanDetailScreen(planId: state.pathParameters['planId']!),
      ),
      _slide(
        Routes.user,
        (state) =>
            UserProfileScreen(username: state.pathParameters['username']!),
      ),
      _slide(Routes.friends, (_) => const FriendsScreen()),
      _slide(Routes.history, (_) => const CheckInHistoryScreen()),
      _slide(Routes.settings, (_) => const SettingsScreen()),
      GoRoute(
        path: _splash,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const _Splash(),
      ),
      GoRoute(
        path: Routes.welcome,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const WelcomeScreen(),
      ),
      GoRoute(
        path: Routes.login,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.join,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const JoinScreen(),
      ),
      GoRoute(
        path: Routes.googleComplete,
        parentNavigatorKey: _rootKey,
        builder: (_, state) {
          final args = state.extra as GoogleCompleteArgs;
          return GoogleCompleteScreen(idToken: args.idToken, email: args.email);
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

String? _redirect(AuthStatus? status, String location) {
  final target = switch (status) {
    AuthStatus.loading || null => _splash,
    AuthStatus.unauthenticated =>
      Routes.auth.contains(location) ? location : Routes.welcome,
    AuthStatus.authenticated =>
      Routes.auth.contains(location) || location == _splash
          ? Routes.map
          : location,
  };
  return target == location ? null : target;
}

StatefulShellBranch _branch(String path, WidgetBuilder screen) =>
    StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (context, _) => screen(context))],
    );

GoRoute _slide(String path, Widget Function(GoRouterState state) screen) =>
    GoRoute(
      path: path,
      parentNavigatorKey: _rootKey,
      pageBuilder: (_, state) =>
          CupertinoPage(key: state.pageKey, child: screen(state)),
    );

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CandelaPalette.night.bg,
    body: CandelaLoader(color: CandelaPalette.night.t2),
  );
}
