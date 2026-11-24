import 'package:latlong2/latlong.dart';

import '../models/atm.dart';

/// Contratto del trasporto pubblico. Le schermate conoscono solo questo: per
/// usare le vere API ATM basterà scrivere un'altra implementazione.
abstract interface class AtmService {
  Future<List<AtmLine>> getLines();

  Future<List<AtmStop>> getStops();

  /// Fermata più vicina, con la distanza in metri; null se non ce ne sono.
  Future<(AtmStop, double)?> findNearestStop(LatLng position);

  /// Viaggi possibili, dal più rapido. Vuota se ATM non collega i due punti.
  Future<List<AtmTrip>> planTrips({
    required LatLng from,
    required LatLng to,
    DateTime? departure,
  });

  /// Posizione dei mezzi di una linea, aggiornata di continuo.
  Stream<List<AtmVehicle>> watchVehicles(String lineId);
}
