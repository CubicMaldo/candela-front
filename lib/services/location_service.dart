import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../theme.dart';

/// Wraps device location access — permissions, position fetching, and the
/// shared "please enable location" dialog used across map and check-in flows.
class LocationService {
  static Future<bool> requestPermission() async {
    final status = await ph.Permission.location.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) {
      await ph.openAppSettings();
      return false;
    }
    final result = await ph.Permission.location.request();
    return result.isGranted;
  }

  static Future<Position?> getCurrentPosition() async {
    final granted = await requestPermission();
    if (!granted) return null;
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

  static Future<bool> isLocationEnabled() =>
      Geolocator.isLocationServiceEnabled();

  static Future<void> showLocationDisabledDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) {
        final p = context.palette;
        return AlertDialog(
          backgroundColor: p.s1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSheet),
          ),
          title: Text(
            'Activa tu ubicación',
            style: candelaType(size: 17, weight: FontWeight.w500, color: p.t1),
          ),
          content: Text(
            'Necesitamos tu ubicación para verificar tus check-ins y mostrarte '
            'eventos cerca de ti.',
            style: candelaType(size: 15, color: p.t2),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: p.t2),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Ahora no'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: p.primary),
              onPressed: () {
                Navigator.of(context).pop();
                Geolocator.openLocationSettings();
              },
              child: const Text('Abrir ajustes'),
            ),
          ],
        );
      },
    );
  }
}
