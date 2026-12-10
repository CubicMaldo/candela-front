/// Every route path in the app. Screens navigate only through these.
abstract final class Routes {
  static const welcome = '/welcome';
  static const login = '/login';
  static const join = '/join';

  /// `extra`: [GoogleCompleteArgs].
  static const googleComplete = '/google-complete';

  static const map = '/map';
  static const feed = '/feed';
  static const plans = '/plans';
  static const profile = '/profile';

  /// `extra`: optional `Place` to preselect.
  static const checkin = '/checkin';
  static const place = '/places/:placeId';
  static const plan = '/plans/:planId';
  static const user = '/u/:username';
  static const friends = '/friends';
  static const history = '/history';
  static const settings = '/settings';

  static const auth = {welcome, login, join, googleComplete};

  static String placeById(String placeId) =>
      '/places/${Uri.encodeComponent(placeId)}';

  static String planById(String planId) =>
      '/plans/${Uri.encodeComponent(planId)}';

  static String userByName(String username) =>
      '/u/${Uri.encodeComponent(username)}';
}

class GoogleCompleteArgs {
  const GoogleCompleteArgs({required this.idToken, required this.email});

  final String idToken;
  final String email;
}
