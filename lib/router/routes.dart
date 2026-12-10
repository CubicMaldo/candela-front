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
  static const friends = '/friends';
  static const history = '/history';
  static const settings = '/settings';

  static const auth = {welcome, login, join, googleComplete};
}

class GoogleCompleteArgs {
  const GoogleCompleteArgs({required this.idToken, required this.email});

  final String idToken;
  final String email;
}
