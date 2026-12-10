import 'package:flutter_riverpod/flutter_riverpod.dart';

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

final friendsProvider = FutureProvider<Friends>((ref) async {
  final api = ref.watch(usersApiProvider);
  final (friends, incoming, outgoing) = await (
    api.getFriends(),
    api.getIncomingRequests(),
    api.getOutgoingRequests(),
  ).wait;
  return Friends(friends: friends, incoming: incoming, outgoing: outgoing);
});
