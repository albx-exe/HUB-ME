import 'package:latlong2/latlong.dart';

enum RadarTargetType { place, event, atmStop }

/// Le due viste del Radar Bussola, scelte in base all'inclinazione.
enum RadarView { radar, map }

/// Elemento inquadrabile: luogo, evento o fermata.
class RadarTarget {
  const RadarTarget({
    required this.id,
    required this.type,
    required this.title,
    required this.position,
  });

  final String id;
  final RadarTargetType type;
  final String title;
  final LatLng position;
}

/// Bersaglio visto dalla posizione e dall'orientamento attuali.
class RadarReading {
  const RadarReading({
    required this.target,
    required this.distanceMeters,
    required this.bearing,
    required this.relativeAngle,
  });

  final RadarTarget target;

  /// Distanza calcolata dal GPS.
  final double distanceMeters;

  /// Direzione del bersaglio rispetto al Nord (0-360).
  final double bearing;

  /// Direzione rispetto a dove punta il telefono: 0 = davanti,
  /// negativo = a sinistra, positivo = a destra.
  final double relativeAngle;

  /// Riporta la differenza tra due direzioni nell'intervallo [-180, 180).
  /// Senza, tra 359° e 1° risulterebbero 358° invece di 2°.
  static double angleDifference(double bearing, double heading) =>
      (bearing - heading + 180) % 360 - 180;
}

/// Istantanea dei tre sensori, prodotta da `SensorRadarService` (fase 2).
/// I valori sono null finché il sensore non risponde, o se manca.
class RadarState {
  const RadarState({
    this.userPosition,
    this.heading,
    this.pitch,
    this.view = RadarView.radar,
    this.mapBlend = 0,
    this.readings = const [],
  });

  /// GPS.
  final LatLng? userPosition;

  /// Bussola: gradi dal Nord.
  final double? heading;

  /// Inclinazione in gradi: 90 = verticale, 0 = appoggiato in piano.
  /// Il giroscopio misura una velocità di rotazione: il service la integra e
  /// la corregge con l'accelerometro, per evitare la deriva.
  final double? pitch;
  final RadarView view;

  /// 0 = radar, 1 = mappa: permette una dissolvenza continua.
  final double mapBlend;
  final List<RadarReading> readings;
}
