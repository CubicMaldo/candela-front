import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import 'network_providers.dart';

/// The server's ceiling on `/api/feed`; one page also feeds
/// [activeFriendsProvider], so the map needs no request of its own.
const _pageSize = 50;

/// The city feed, accumulated across pages.
class FeedNotifier extends AsyncNotifier<FeedPage> {
  bool _loadingMore = false;

  @override
  Future<FeedPage> build() {
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    return ref
        .watch(feedApiProvider)
        .getFeed(limit: _pageSize, cancelToken: cancelToken);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final next = await ref
          .read(feedApiProvider)
          .getFeed(cursor: current.nextCursor, limit: _pageSize);
      if (state.value != current) return;
      state = AsyncData(
        FeedPage(
          events: [...current.events, ...next.events],
          nextCursor: next.nextCursor,
        ),
      );
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> refresh() {
    ref.invalidateSelf();
    return future;
  }
}

final feedProvider = AsyncNotifierProvider.autoDispose<FeedNotifier, FeedPage>(
  FeedNotifier.new,
);

/// Friends with a live check-in, one entry each, most recent first. There is
/// no dedicated endpoint, so it is derived from the feed.
final activeFriendsProvider = FutureProvider.autoDispose<List<CheckInEvent>>((ref) async {
  final page = await ref.watch(feedProvider.future);
  final seen = <String>{};
  return [
    for (final e in page.events)
      if (e.user.isFriend && seen.add(e.user.userId)) e,
  ];
});
