import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../theme.dart';

/// Wraps device location access — permissions, position fetching, and the
/// shared "please enable location" dialog used across map and check-in flows.
class LocationService {
  static bool _isGranted(LocationPermission permission) =>
      permission == LocationPermission.whileInUse ||
      permission == LocationPermission.always;

  static Future<bool> requestPermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return _isGranted(permission);
  }

  static Future<Position?> getCurrentPosition() async {
    if (!await requestPermission()) return null;
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> showLocationDisabledDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Activa tu ubicación'),
        content: const Text(
          'Necesitamos tu ubicación para verificar tus check-ins y mostrarte '
          'eventos cerca de ti.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Ahora no'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.palette.primary,
            ),
            onPressed: () async {
              Navigator.of(context).pop();
              final granted = _isGranted(await Geolocator.checkPermission());
              await (granted
                  ? Geolocator.openLocationSettings()
                  : Geolocator.openAppSettings());
            },
            child: const Text('Abrir ajustes'),
          ),
        ],
      ),
    );
  }
}
