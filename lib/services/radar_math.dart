import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../core/utils/geo_utils.dart';
import '../models/radar.dart';

// Calcoli del radar, separati dai sensori per poterli testare senza telefono.

/// Inclinazione del telefono con un filtro complementare.
///
/// Il giroscopio è rapido ma accumula errore (deriva); l'accelerometro indica
/// la gravità, senza deriva ma con molto rumore. Si integra il giroscopio e lo
/// si riporta dolcemente verso l'accelerometro.
class TiltFilter {
  /// Secondi in cui l'accelerometro corregge il giroscopio.
  static const _timeConstant = 0.5;

  double? _pitch;
  double? _measured;

  /// Gradi: 90 = verticale, 0 = in piano con lo schermo in alto.
  double? get pitch => _pitch;

  /// Asse Y = lato lungo del telefono, asse Z = fuori dallo schermo (m/s²).
  void addAccelerometer(double y, double z) {
    // Con valori così piccoli la direzione della gravità non è affidabile.
    if (math.sqrt(y * y + z * z) < 2) return;
    _measured = math.atan2(y, z) * 180 / math.pi;
    _pitch ??= _measured;
  }

  /// Senza giroscopio si usa il solo accelerometro, appena smussato.
  void followAccelerometer() {
    final current = _pitch;
    final measured = _measured;
    if (current == null || measured == null) return;
    _pitch = _wrap(current + _wrap(measured - current) * 0.2);
  }

  /// [rateX]: velocità attorno all'asse X, in radianti al secondo.
  void addGyroscope(double rateX, double seconds) {
    final current = _pitch;
    final measured = _measured;
    if (current == null || measured == null) return;
    if (seconds <= 0 || seconds > 1) return; // app rimasta in pausa
    final integrated = current + rateX * 180 / math.pi * seconds;
    final correction = seconds / (_timeConstant + seconds);
    _pitch = _wrap(integrated + _wrap(measured - integrated) * correction);
  }

  static double _wrap(double angle) => (angle + 180) % 360 - 180;
}

/// Smussa la bussola lavorando su un cerchio: la media tra 359° e 1° è 0°.
class HeadingFilter {
  static const _smoothing = 0.25;

  double? _heading;
  double? get heading => _heading;

  void add(double measured) {
    final current = _heading;
    _heading = current == null
        ? measured % 360
        : (current +
                  RadarReading.angleDifference(measured, current) *
                      _smoothing) %
              360;
  }
}

/// Sceglie tra radar e mappa. Le due soglie diverse (isteresi) evitano che la
/// vista sfarfalli quando il telefono è vicino al limite.
class RadarViewSelector {
  static const toMapBelow = 50.0;
  static const toRadarAbove = 65.0;

  RadarView _view = RadarView.radar;

  RadarView update(double pitch) {
    if (pitch < toMapBelow) _view = RadarView.map;
    if (pitch > toRadarAbove) _view = RadarView.radar;
    return _view;
  }

  /// 0 = radar, 1 = mappa, valori intermedi per la dissolvenza.
  static double mapBlend(double pitch) =>
      ((toRadarAbove - pitch) / (toRadarAbove - toMapBelow)).clamp(0.0, 1.0);
}

/// Distanza e direzione di ogni bersaglio entro [maxMeters], dal più vicino.
List<RadarReading> computeReadings({
  required List<RadarTarget> targets,
  required LatLng position,
  required double heading,
  required double maxMeters,
}) {
  final readings = <RadarReading>[];
  for (final target in targets) {
    final distance = distanceMeters(position, target.position);
    if (distance > maxMeters) continue;
    final bearing = bearingDegrees(position, target.position);
    readings.add(
      RadarReading(
        target: target,
        distanceMeters: distance,
        bearing: bearing,
        relativeAngle: RadarReading.angleDifference(bearing, heading),
      ),
    );
  }
  return readings..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
}
