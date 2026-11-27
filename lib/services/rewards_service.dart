import 'package:latlong2/latlong.dart';

import '../core/utils/geo_utils.dart';

/// Premio sbloccato dopo un certo numero di visite.
class Reward {
  const Reward(this.visits, this.title, this.description);

  final int visits;
  final String title;
  final String description;
}

/// Gamification: visite verificate con il GPS e premi.
///
/// Nel prototipo i premi sono esempi: vanno concordati con esercenti reali,
/// che verificheranno il codice. La posizione del telefono si può falsificare,
/// quindi in produzione la verifica andrebbe fatta anche sul server.
abstract final class RewardsService {
  /// Distanza massima dal posto per considerare valida la visita.
  static const checkInRadiusMeters = 150.0;

  static const rewards = [
    Reward(
      3,
      'Esploratore',
      'Esempio: sconto 10% su una granita in un bar aderente.',
    ),
    Reward(
      6,
      'Viaggiatore',
      'Esempio: sconto 15% su un pranzo tipico in un locale aderente.',
    ),
    Reward(
      10,
      'Messinese doc',
      'Esempio: ingresso ridotto in un museo o attività aderente.',
    ),
  ];

  static bool isNear(LatLng user, LatLng place) =>
      distanceMeters(user, place) <= checkInRadiusMeters;

  static List<Reward> unlocked(int visits) =>
      rewards.where((reward) => visits >= reward.visits).toList();

  static Reward? next(int visits) =>
      rewards.where((reward) => visits < reward.visits).firstOrNull;

  /// Codice da mostrare all'esercente: stabile per utente e premio.
  static String couponCode(String userId, Reward reward) {
    var hash = 0;
    for (final unit in '$userId-${reward.visits}'.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 'HUBME-${hash.toRadixString(36).toUpperCase().padLeft(6, '0')}';
  }
}
