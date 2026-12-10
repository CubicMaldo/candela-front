import 'package:flutter_riverpod/misc.dart';

import 'feed_provider.dart';
import 'friends_provider.dart';
import 'places_provider.dart';
import 'plans_provider.dart';
import 'profile_provider.dart';

/// `ref.invalidate` from either a `WidgetRef` or a `Ref`, e.g.
/// `invalidateAfterCheckIn(ref.invalidate)`.
typedef Invalidate = void Function(ProviderOrFamily provider);

void _invalidate(Invalidate invalidate, List<ProviderOrFamily> providers) {
  for (final provider in providers) {
    invalidate(provider);
  }
}

void invalidateAfterCheckIn(Invalidate invalidate) => _invalidate(invalidate, [
  nearbyPlacesProvider,
  placeDetailProvider,
  placeEventsProvider,
  feedProvider,
  plansProvider,
  myProfileProvider,
  myCheckInsProvider,
]);

void invalidateAfterPlanMutation(Invalidate invalidate) =>
    _invalidate(invalidate, [
      plansProvider,
      nearbyOpenPlansProvider,
      openPlansOnMapProvider,
    ]);

void invalidateAfterSocialMutation(Invalidate invalidate) => _invalidate(
  invalidate,
  [friendsProvider, feedProvider, myProfileProvider, publicProfileProvider],
);

/// Live map layers (friends checked in now, open plans), refreshed when the
/// user comes back to the map tab.
void refreshMapLiveData(Invalidate invalidate) => _invalidate(invalidate, [
  feedProvider,
  nearbyOpenPlansProvider,
  plansProvider,
]);

/// Drops every cached piece of the signed-in user's data, on sign-out and on
/// session expiry.
void invalidateAllUserData(Invalidate invalidate) => _invalidate(invalidate, [
  userLocationProvider,
  selectedCategoryProvider,
  nearbyPlacesProvider,
  placeDetailProvider,
  placeEventsProvider,
  checkInPlacesProvider,
  feedProvider,
  plansProvider,
  nearbyOpenPlansProvider,
  openPlansOnMapProvider,
  myProfileProvider,
  myCheckInsProvider,
  publicProfileProvider,
  friendsProvider,
]);
