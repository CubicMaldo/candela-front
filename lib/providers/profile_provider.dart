import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import 'network_providers.dart';

final myProfileProvider = FutureProvider.autoDispose<User>(
  (ref) => ref.watch(usersApiProvider).getMyProfile(),
);

/// The user's latest check-ins; the profile shows the first few, the history
/// screen all of them.
final myCheckInsProvider = FutureProvider.autoDispose<List<MyCheckIn>>(
  (ref) => ref.watch(checkInApiProvider).getMyCheckIns(limit: 50),
);

final publicProfileProvider = FutureProvider.autoDispose.family<PublicProfile, String>(
  (ref, username) => ref.watch(usersApiProvider).getPublicProfile(username),
);
