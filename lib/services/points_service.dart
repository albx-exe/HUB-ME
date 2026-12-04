import 'dart:math' as math;

import '../models/challenge.dart';
import '../models/user_account.dart';
import 'rewards_service.dart';

/// Traguardo che sblocca degli sconti.
class Discount {
  const Discount(this.points, this.count, this.title, this.description);

  final int points;

  /// Quanti sconti sblocca.
  final int count;
  final String title;
  final String description;
}

/// Gamification a punti.
///
/// - 10 punti per ogni evento a cui si partecipa (GPS sul posto durante
///   l'evento);
/// - 5 punti per ogni posto del "Programma Avventura" raggiunto e
///   verificato con il GPS;
/// - più o meno i punti vinti o persi nelle sfide tra amici.
///
/// I punti non si salvano: si ricalcolano da check-in e sfide, così nessuno
/// deve scrivere nel profilo di un altro. Massimo 200 per profilo.
abstract final class PointsService {
  static const maxPoints = 200;
  static const eventPoints = 10;
  static const adventurePlacePoints = 5;

  /// Puntata massima di una sfida.
  static const maxStake = 20;

  static const discounts = [
    Discount(
      50,
      1,
      'Esploratore',
      'Esempio: 10% su una granita in un bar aderente.',
    ),
    Discount(
      100,
      2,
      'Viaggiatore',
      'Esempio: 15% su un pranzo tipico e su un giro in barca.',
    ),
    Discount(
      150,
      1,
      'Conoscitore',
      'Esempio: ingresso ridotto in un museo aderente.',
    ),
    Discount(
      200,
      2,
      'Messinese doc',
      'Esempio: 20% in due attività aderenti a scelta.',
    ),
  ];

  /// Punti da check-in, prima delle sfide.
  static int earned(UserAccount user) =>
      user.eventCheckIns.length * eventPoints +
      user.adventureVisits.length * adventurePlacePoints;

  /// Saldo: check-in più vincite meno perdite, tra 0 e [maxPoints].
  static int balance(UserAccount user, Iterable<Challenge> challenges) {
    final net = challenges.fold(
      0,
      (sum, challenge) => sum + challenge.netFor(user.id),
    );
    return (earned(user) + net).clamp(0, maxPoints);
  }

  /// Punti bloccati come puntata in sfide non ancora decise.
  static int locked(
    String userId,
    Iterable<Challenge> challenges,
    DateTime now,
  ) => challenges
      .where(
        (challenge) =>
            !challenge.isSettled &&
            challenge.statusOf(userId) == ParticipantStatus.accepted &&
            // Finita senza avversari: la puntata torna libera.
            !(challenge.isOverAt(now) && challenge.accepted.length < 2),
      )
      .fold(0, (sum, challenge) => sum + challenge.stake);

  /// Punti che si possono ancora puntare.
  static int available(
    UserAccount user,
    Iterable<Challenge> challenges,
    DateTime now,
  ) =>
      math.max(0, balance(user, challenges) - locked(user.id, challenges, now));

  /// Puntata massima: 20, ma non più di quanto ha libero il creatore né
  /// l'invitato più "povero" (se ha 12 punti, si punta al massimo 12).
  static int maxStakeFor({
    required int creatorAvailable,
    required Iterable<int> inviteesAvailable,
  }) => [maxStake, creatorAvailable, ...inviteesAvailable].reduce(math.min);

  static List<Discount> unlocked(int points) =>
      discounts.where((discount) => points >= discount.points).toList();

  static Discount? next(int points) =>
      discounts.where((discount) => points < discount.points).firstOrNull;

  /// Sconti sbloccati in totale (1 + 2 + 1 + 2 = 6 a 200 punti).
  static int discountCount(int points) =>
      unlocked(points).fold(0, (sum, discount) => sum + discount.count);

  static List<String> couponCodes(String userId, Discount discount) => [
    for (var i = 0; i < discount.count; i++)
      RewardsService.couponCode(userId, 'p${discount.points}-$i'),
  ];

  /// Tappe concordate fatte da [user] mentre la sfida era in corso.
  static int scoreFor(Challenge challenge, UserAccount user) => challenge
      .targets
      .where((target) => hasDone(challenge, user, target.id))
      .length;

  /// Vero se [user] ha fatto la tappa [targetId] durante la sfida.
  static bool hasDone(Challenge challenge, UserAccount user, String targetId) {
    bool inWindow(DateTime? date) =>
        date != null &&
        !date.isBefore(challenge.startDate) &&
        !date.isAfter(challenge.endDate);
    return switch (challenge.goal) {
      ChallengeGoal.places =>
        inWindow(user.placeCheckIns[targetId]) ||
            inWindow(user.adventureVisits[targetId]) ||
            inWindow(user.visits[targetId]),
      ChallengeGoal.events => inWindow(user.eventCheckIns[targetId]),
    };
  }
}
