import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import 'network_providers.dart';
import 'places_provider.dart';

class MyPlans {
  const MyPlans({required this.incoming, required this.outgoing});

  final List<Plan> incoming;
  final List<Plan> outgoing;
}

final plansProvider = FutureProvider<MyPlans>((ref) async {
  final api = ref.watch(plansApiProvider);
  final (incoming, outgoing) = await (
    api.getIncomingPlans(),
    api.getOutgoingPlans(),
  ).wait;
  return MyPlans(incoming: incoming, outgoing: outgoing);
});

/// Open plans near the user that they can join (excludes their own).
final nearbyOpenPlansProvider = FutureProvider<List<OpenPlan>>((ref) async {
  final location = await ref.watch(userLocationProvider.future);
  final cancelToken = CancelToken();
  ref.onDispose(cancelToken.cancel);
  return ref
      .watch(plansApiProvider)
      .discoverOpenPlans(
        lat: location.lat,
        lon: location.lon,
        cancelToken: cancelToken,
      );
});

/// Plan pins for the map: [nearbyOpenPlansProvider] plus the user's own
/// pending open plans. Discover excludes those, and without them a freshly
/// created plan is invisible on the map and re-creating it hits the API's
/// duplicate error.
final openPlansOnMapProvider = FutureProvider<List<OpenPlan>>((ref) async {
  final (discovered, mine, places) = await (
    ref.watch(nearbyOpenPlansProvider.future),
    ref.watch(plansProvider.future),
    ref.watch(nearbyPlacesProvider.future),
  ).wait;
  final placesById = {for (final p in places) p.placeId: p};
  return [
    for (final plan in mine.outgoing)
      if (plan.isOpen && plan.status == PlanStatus.pending)
        if (placesById[plan.place.placeId] case final place?)
          OpenPlan(
            planId: plan.planId,
            visibility: plan.visibility,
            message: plan.message,
            deadlineHours: plan.deadlineHours,
            deadlineAt: plan.deadlineAt,
            creator: plan.creator,
            placeId: place.placeId,
            placeName: place.name,
            placeCategory: place.category,
            lat: place.lat,
            lon: place.lon,
            participantCount: plan.participantCount,
            isMine: true,
          ),
    ...discovered,
  ];
});

final planDetailProvider = FutureProvider.family<Plan, String>(
  (ref, planId) => ref.watch(plansApiProvider).getPlanById(planId),
);
