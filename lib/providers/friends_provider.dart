import 'dart:async' show AsyncError;

import 'package:flutter_riverpod/flutter_riverpod.dart' hide AsyncError;

import '../models.dart';
import 'network_providers.dart';

class Friends {
  const Friends({required this.friends, required this.incoming});

  final List<FeedUser> friends;
  final List<FriendRequest> incoming;
}

final friendsProvider = FutureProvider.autoDispose<Friends>((ref) async {
  final api = ref.watch(usersApiProvider);
  try {
    final (friends, incoming) = await (
      api.getFriends(),
      api.getIncomingRequests(),
    ).wait;
    return Friends(friends: friends, incoming: incoming);
  } on ParallelWaitError catch (e) {
    final (e1, e2) = e.errors as (AsyncError?, AsyncError?);
    final err = e1 ?? e2;
    if (err != null) Error.throwWithStackTrace(err.error, err.stackTrace);
    rethrow;
  }
});
