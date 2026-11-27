import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const _earthRadiusMeters = 6371000.0;

double _radians(double degrees) => degrees * math.pi / 180;

/// Distanza in metri con la formula di Haversine.
double distanceMeters(LatLng a, LatLng b) {
  final dLat = _radians(b.latitude - a.latitude);
  final dLng = _radians(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_radians(a.latitude)) *
          math.cos(_radians(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
}

/// Direzione da [a] a [b] in gradi: 0 = Nord, 90 = Est.
double bearingDegrees(LatLng a, LatLng b) {
  final lat1 = _radians(a.latitude);
  final lat2 = _radians(b.latitude);
  final dLng = _radians(b.longitude - a.longitude);
  final y = math.sin(dLng) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
  return (math.atan2(y, x) * 180 / math.pi) % 360;
}
