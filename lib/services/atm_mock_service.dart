import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../core/utils/geo_utils.dart';
import '../core/utils/json_utils.dart';
import '../models/atm.dart';
import 'atm_service.dart';

/// Simulatore ATM: coordinate reali, orari simulati.
///
/// Le corse partono da entrambi i capolinea a intervalli regolari e avanzano a
/// velocità media costante. La posizione dipende solo dall'ora, quindi orari
/// di arrivo e mappa sono sempre coerenti tra loro e tra telefoni diversi.
class AtmMockService implements AtmService {
  AtmMockService({AssetBundle? bundle, DateTime Function()? clock})
    : _bundle = bundle ?? rootBundle,
      _clock = clock ?? DateTime.now;

  static const _walkingMetersPerSecond = 1.25;

  /// Oltre questa distanza a piedi il viaggio non viene proposto.
  static const maxWalkingMeters = 1500.0;

  final AssetBundle _bundle;
  final DateTime Function() _clock;
  Future<_Network>? _network;

  Future<_Network> _load() => _network ??= _readNetwork();

  Future<_Network> _readNetwork() async {
    final text = await _bundle.loadString('assets/data/atm.json');
    final json = jsonDecode(text) as JsonMap;
    return _Network(
      readList(json, 'stops', AtmStop.fromJson),
      readList(json, 'lines', AtmLine.fromJson),
    );
  }

  @override
  Future<List<AtmLine>> getLines() async => (await _load()).lines;

  @override
  Future<List<AtmStop>> getStops() async => (await _load()).stops;

  @override
  Future<(AtmStop, double)?> findNearestStop(LatLng position) async {
    (AtmStop, double)? nearest;
    for (final stop in (await _load()).stops) {
      final distance = distanceMeters(position, stop.position);
      if (nearest == null || distance < nearest.$2) nearest = (stop, distance);
    }
    return nearest;
  }

  @override
  Future<List<AtmTrip>> planTrips({
    required LatLng from,
    required LatLng to,
    DateTime? departure,
  }) async {
    final network = await _load();
    final start = departure ?? _clock();
    final results = <(AtmTrip, DateTime)>[];

    for (final route in network.routes.values) {
      (AtmTrip, DateTime)? best;
      for (final boarding in route.stops) {
        final walk = distanceMeters(from, boarding.stop.position);
        if (walk > maxWalkingMeters) continue;
        final arrivalOnFoot = start.add(_walkingTime(walk));

        for (final alighting in route.stops) {
          if (boarding.stop.id == alighting.stop.id) continue;
          final finalWalk = distanceMeters(alighting.stop.position, to);
          if (finalWalk > maxWalkingMeters) continue;

          final forward = alighting.offset > boarding.offset;
          final vehicleAt = route.nextArrival(
            boarding.offset,
            forward,
            arrivalOnFoot,
          );
          final ride = route.travelTime(
            (alighting.offset - boarding.offset).abs(),
          );
          final end = vehicleAt.add(ride).add(_walkingTime(finalWalk));
          if (best != null && !end.isBefore(best.$2)) continue;
          best = (
            AtmTrip(
              line: route.line,
              boardingStop: boarding.stop,
              alightingStop: alighting.stop,
              walkingMeters: walk,
              finalWalkingMeters: finalWalk,
              estimatedArrival: vehicleAt,
              rideDuration: ride,
              isSimulated: true,
            ),
            end,
          );
        }
      }
      if (best != null) results.add(best);
    }
    results.sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final result in results) result.$1];
  }

  @override
  Stream<List<AtmVehicle>> watchVehicles(String lineId) async* {
    final route = (await _load()).routes[lineId];
    if (route == null) {
      yield const [];
      return;
    }
    yield route.vehiclesAt(_clock());
    yield* Stream.periodic(
      const Duration(seconds: 1),
      (_) => route.vehiclesAt(_clock()),
    );
  }

  static Duration _walkingTime(double meters) =>
      Duration(seconds: (meters / _walkingMetersPerSecond).round());
}

/// Fermata con la sua distanza dall'inizio del tracciato.
typedef _RouteStop = ({AtmStop stop, double offset});

class _Network {
  _Network(this.stops, this.lines) {
    final byId = {for (final stop in stops) stop.id: stop};
    for (final line in lines) {
      if (line.path.length < 2) continue;
      routes[line.id] = _Route(
        line,
        line.stopIds.map((id) => byId[id]).nonNulls.toList(),
      );
    }
  }

  final List<AtmStop> stops;
  final List<AtmLine> lines;
  final Map<String, _Route> routes = {};
}

/// Linea con le distanze precalcolate lungo il tracciato.
class _Route {
  _Route(this.line, List<AtmStop> lineStops) {
    for (var i = 1; i < line.path.length; i++) {
      _offsets.add(
        _offsets.last + distanceMeters(line.path[i - 1], line.path[i]),
      );
    }
    var from = 0.0;
    for (final stop in lineStops) {
      from = _offsetOf(stop.position, from);
      stops.add((stop: stop, offset: from));
    }
  }

  final AtmLine line;
  final List<_RouteStop> stops = [];
  final List<double> _offsets = [0];

  double get length => _offsets.last;
  double get _metersPerSecond => line.averageSpeedKmh / 3.6;
  int get _headwayMs => line.headwayMinutes * 60000;

  Duration travelTime(double meters) =>
      Duration(milliseconds: (meters / _metersPerSecond * 1000).round());

  /// Primo passaggio alla fermata non prima di [after].
  DateTime nextArrival(double offset, bool forward, DateTime after) {
    final fromTerminus = forward ? offset : length - offset;
    final delay = travelTime(fromTerminus).inMilliseconds;
    final trip = ((after.millisecondsSinceEpoch - delay) / _headwayMs).ceil();
    return DateTime.fromMillisecondsSinceEpoch(trip * _headwayMs + delay);
  }

  List<AtmVehicle> vehiclesAt(DateTime now) {
    final nowMs = now.millisecondsSinceEpoch;
    final tripMs = travelTime(length).inMilliseconds;
    final vehicles = <AtmVehicle>[];
    for (final forward in [true, false]) {
      for (
        var trip = nowMs ~/ _headwayMs;
        nowMs - trip * _headwayMs <= tripMs;
        trip--
      ) {
        final run = (nowMs - trip * _headwayMs) / 1000 * _metersPerSecond;
        final (position, bearing) = _pointAt(forward ? run : length - run);
        vehicles.add(
          AtmVehicle(
            id: '${line.id}-${forward ? 'A' : 'R'}-$trip',
            lineId: line.id,
            position: position,
            bearing: forward ? bearing : (bearing + 180) % 360,
            updatedAt: now,
            isSimulated: true,
          ),
        );
      }
    }
    return vehicles;
  }

  /// Punto del tracciato a [offset] metri dall'inizio, e direzione.
  (LatLng, double) _pointAt(double offset) {
    final target = offset.clamp(0.0, length);
    var i = 1;
    while (i < _offsets.length - 1 && _offsets[i] < target) {
      i++;
    }
    final a = line.path[i - 1];
    final b = line.path[i];
    final segment = _offsets[i] - _offsets[i - 1];
    final t = segment == 0 ? 0.0 : (target - _offsets[i - 1]) / segment;
    return (_interpolate(a, b, t), bearingDegrees(a, b));
  }

  /// Punto del tracciato più vicino alla fermata, cercato da [from] in avanti
  /// perché le fermate sono elencate in ordine di percorrenza.
  double _offsetOf(LatLng position, double from) {
    var bestOffset = from;
    var bestDistance = double.infinity;
    for (var i = 1; i < line.path.length; i++) {
      final segment = _offsets[i] - _offsets[i - 1];
      final steps = (segment / 15).ceil().clamp(1, 1000);
      for (var step = 0; step <= steps; step++) {
        final offset = _offsets[i - 1] + segment * step / steps;
        if (offset < from) continue;
        final point = _interpolate(
          line.path[i - 1],
          line.path[i],
          step / steps,
        );
        final distance = distanceMeters(position, point);
        if (distance < bestDistance) {
          bestDistance = distance;
          bestOffset = offset;
        }
      }
    }
    return bestOffset;
  }

  static LatLng _interpolate(LatLng a, LatLng b, double t) => LatLng(
    a.latitude + (b.latitude - a.latitude) * t,
    a.longitude + (b.longitude - a.longitude) * t,
  );
}
