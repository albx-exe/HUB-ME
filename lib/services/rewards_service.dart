import 'package:latlong2/latlong.dart';

import '../core/utils/geo_utils.dart';

/// Verifica GPS delle visite e codici sconto.
///
/// La posizione del telefono si può falsificare: in produzione la verifica
/// andrebbe fatta anche su un server, e gli sconti vanno concordati con
/// esercenti reali che controllano il codice.
abstract final class RewardsService {
  /// Distanza massima dal posto per considerare valida la visita.
  static const checkInRadiusMeters = 150.0;

  static bool isNear(LatLng user, LatLng place) =>
      distanceMeters(user, place) <= checkInRadiusMeters;

  /// Codice da mostrare all'esercente: stabile per utente e premio.
  static String couponCode(String userId, String rewardKey) {
    var hash = 0;
    for (final unit in '$userId-$rewardKey'.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 'HUBME-${hash.toRadixString(36).toUpperCase().padLeft(6, '0')}';
  }
}
