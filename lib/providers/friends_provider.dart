import 'dart:async' show AsyncError;

import 'package:flutter_riverpod/flutter_riverpod.dart' hide AsyncError;

import '../models.dart';
import 'network_providers.dart';

class Friends {
  const Friends({
    required this.friends,
    required this.incoming,
    required this.outgoing,
  });

  final List<FeedUser> friends;
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
}

final friendsProvider = FutureProvider.autoDispose<Friends>((ref) async {
  final api = ref.watch(usersApiProvider);
  try {
    final (friends, incoming, outgoing) = await (
      api.getFriends(),
      api.getIncomingRequests(),
      api.getOutgoingRequests(),
    ).wait;
    return Friends(friends: friends, incoming: incoming, outgoing: outgoing);
  } on ParallelWaitError catch (e) {
    final (e1, e2, e3) = e.errors as (AsyncError?, AsyncError?, AsyncError?);
    final err = e1 ?? e2 ?? e3;
    if (err != null) Error.throwWithStackTrace(err.error, err.stackTrace);
    rethrow;
  }
});
