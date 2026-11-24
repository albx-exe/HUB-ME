import 'package:latlong2/latlong.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';

/// Mezzi selezionabili nella navigazione.
enum TravelMode {
  walk('A piedi'),
  car('Auto'),
  atmBus('Autobus ATM');

  const TravelMode(this.label);
  final String label;
}

enum AtmLineType { tram, shuttle, bus }

/// Fermata ATM.
class AtmStop {
  const AtmStop({
    required this.id,
    required this.name,
    required this.position,
  });

  final String id;
  final String name;
  final LatLng position;

  factory AtmStop.fromJson(JsonMap json) => AtmStop(
        id: readString(json, 'id'),
        name: readString(json, 'name'),
        position: readLatLng(json, 'position') ?? AppConstants.messinaCenter,
      );

  JsonMap toJson() =>
      {'id': id, 'name': name, 'position': writeLatLng(position)};
}

/// Linea ATM (es. Tram, Shuttle 100, Linea 32).
class AtmLine {
  const AtmLine({
    required this.id,
    required this.name,
    required this.type,
    required this.stopIds,
    required this.path,
    required this.headwayMinutes,
    this.averageSpeedKmh = 18,
    this.notice = '',
  });

  final String id;
  final String name;
  final AtmLineType type;

  /// Fermate in ordine di percorrenza.
  final List<String> stopIds;

  /// Tracciato da disegnare sulla mappa.
  final List<LatLng> path;

  /// Minuti tra una corsa e la successiva.
  final int headwayMinutes;

  /// Velocità media, soste comprese: serve al simulatore.
  final double averageSpeedKmh;

  /// Avviso da mostrare (es. servizio sospeso, orari indicativi).
  final String notice;

  factory AtmLine.fromJson(JsonMap json) => AtmLine(
        id: readString(json, 'id'),
        name: readString(json, 'name'),
        type: AtmLineType.values.asNameMap()[json['type']] ?? AtmLineType.bus,
        stopIds: readStringList(json, 'stopIds'),
        path: readList(json, 'path', parseLatLng).nonNulls.toList(),
        headwayMinutes: readInt(json, 'headwayMinutes', 20).clamp(1, 240),
        averageSpeedKmh:
            readDouble(json, 'averageSpeedKmh', 18).clamp(1.0, 100.0),
        notice: readString(json, 'notice'),
      );

  JsonMap toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'stopIds': stopIds,
        'path': path.map(writeLatLng).toList(),
        'headwayMinutes': headwayMinutes,
        'averageSpeedKmh': averageSpeedKmh,
        'notice': notice,
      };
}

/// Posizione di un veicolo in un dato istante. Non viene salvata.
class AtmVehicle {
  const AtmVehicle({
    required this.id,
    required this.lineId,
    required this.position,
    required this.bearing,
    required this.updatedAt,
    required this.isSimulated,
  });

  final String id;
  final String lineId;
  final LatLng position;

  /// Direzione di marcia in gradi, 0 = Nord.
  final double bearing;
  final DateTime updatedAt;

  /// Vero finché i dati arrivano dal simulatore: l'interfaccia deve dirlo.
  final bool isSimulated;
}

/// Proposta di viaggio: fermata più vicina, arrivo e durata.
class AtmTrip {
  const AtmTrip({
    required this.line,
    required this.boardingStop,
    required this.alightingStop,
    required this.walkingMeters,
    required this.estimatedArrival,
    required this.finalWalkingMeters,
    required this.rideDuration,
    required this.isSimulated,
  });

  final AtmLine line;
  final AtmStop boardingStop;
  final AtmStop alightingStop;

  /// Distanza a piedi fino alla fermata di salita.
  final double walkingMeters;

  /// Distanza a piedi dalla fermata di discesa alla meta.
  final double finalWalkingMeters;

  /// Arrivo stimato del mezzo alla fermata.
  final DateTime estimatedArrival;
  final Duration rideDuration;
  final bool isSimulated;
}
