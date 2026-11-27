import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Posizione singola per la navigazione; null se non è disponibile.
///
/// Per rispondere subito usa, nell'ordine: la posizione già trovata da poco,
/// l'ultima nota al telefono se recente, e solo allora una nuova lettura con
/// precisione media (più rapida e meno costosa del GPS pieno).
class LocationService {
  static const _freshFor = Duration(minutes: 2);

  static LatLng? _cached;
  static DateTime? _cachedAt;

  /// [fresh]: per verificare una visita serve una lettura nuova.
  Future<LatLng?> currentPosition({
    required bool privacyConsent,
    bool fresh = false,
  }) async {
    if (!privacyConsent) return null;
    final cachedAt = _cachedAt;
    if (!fresh &&
        _cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _freshFor) {
      return _cached;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final last = await Geolocator.getLastKnownPosition();
      final position =
          !fresh &&
              last != null &&
              DateTime.now().difference(last.timestamp) < _freshFor
          ? last
          : await Geolocator.getCurrentPosition(
              locationSettings: LocationSettings(
                accuracy: fresh
                    ? LocationAccuracy.high
                    : LocationAccuracy.medium,
                timeLimit: Duration(seconds: 6),
              ),
            );
      _cachedAt = DateTime.now();
      return _cached = LatLng(position.latitude, position.longitude);
    } catch (_) {
      return null;
    }
  }
}
