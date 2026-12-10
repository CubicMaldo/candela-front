import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../config.dart';
import '../models.dart';
import '../services/location_service.dart';
import 'network_providers.dart';

class UserLocation {
  const UserLocation(this.lat, this.lon) : isFallback = false;
  const UserLocation.fallback()
    : lat = fallbackLat,
      lon = fallbackLon,
      isFallback = true;

  final double lat;
  final double lon;

  /// True when the device position was unavailable and [lat]/[lon] point at
  /// Barranquilla instead.
  final bool isFallback;
}

final userLocationProvider = FutureProvider.autoDispose<UserLocation>((ref) async {
  final position = await LocationService.getCurrentPosition();
  return position == null
      ? const UserLocation.fallback()
      : UserLocation(position.latitude, position.longitude);
});

class SelectedCategory extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? category) => state = category;
}

/// Raw `Place.category` value of the active map chip; null means all.
final selectedCategoryProvider = NotifierProvider.autoDispose<SelectedCategory, String?>(
  SelectedCategory.new,
);

final nearbyPlacesProvider = FutureProvider.autoDispose<List<Place>>((ref) async {
  final location = await ref.watch(userLocationProvider.future);
  final cancelToken = CancelToken();
  ref.onDispose(cancelToken.cancel);
  return ref
      .watch(placesApiProvider)
      .getNearbyPlaces(
        lat: location.lat,
        lon: location.lon,
        cancelToken: cancelToken,
      );
});

/// [nearbyPlacesProvider] narrowed to [selectedCategoryProvider]; switching
/// chips re-filters the loaded list without another request.
final filteredPlacesProvider = Provider.autoDispose<AsyncValue<List<Place>>>((ref) {
  final category = ref.watch(selectedCategoryProvider);
  return ref
      .watch(nearbyPlacesProvider)
      .whenData(
        (places) => category == null
            ? places
            : places.where((p) => p.category == category).toList(),
      );
});

final placeDetailProvider = FutureProvider.autoDispose.family<Place, String>(
  (ref, placeId) => ref.watch(placesApiProvider).getPlaceDetail(placeId),
);

final placeEventsProvider = FutureProvider.autoDispose
    .family<List<CheckInEvent>, String>(
      (ref, placeId) => ref.watch(feedApiProvider).getEventFeed(placeId),
    );

final checkInPlacesProvider = FutureProvider.autoDispose<(List<Place>, Position?)>(
  (ref) async {
    final position = await LocationService.getCurrentPosition();
    final places = await ref
        .watch(placesApiProvider)
        .getNearbyPlaces(
          lat: position?.latitude ?? fallbackLat,
          lon: position?.longitude ?? fallbackLon,
        );
    return (places, position);
  },
);
