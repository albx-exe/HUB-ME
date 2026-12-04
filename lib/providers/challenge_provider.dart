import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/challenge.dart';
import '../models/user_account.dart';
import '../services/jsonbin_service.dart';
import '../services/points_service.dart';

/// Sfide tra amici e saldo punti.
///
/// Si caricano tutte le sfide del bin: servono anche quelle degli altri per
/// calcolare quanti punti ha libero un amico prima di invitarlo.
class ChallengeProvider extends ChangeNotifier {
  ChallengeProvider({required this.database, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  JsonBinService database;
  final DateTime Function() _clock;

  UserAccount? _user;
  List<Challenge> _all = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime get now => _clock();

  /// Vero se gli amici ricevono gli inviti (bin delle sfide configurato).
  bool get isShared => database.sharesChallenges;

  List<Challenge> get all => _all;

  /// Sfide in cui l'utente è coinvolto, dalla più recente.
  List<Challenge> get mine {
    final me = _user?.id;
    if (me == null) return const [];
    return _all.where((item) => item.participantById(me) != null).toList();
  }

  /// Inviti a cui l'utente deve ancora rispondere.
  List<Challenge> get invitations => mine
      .where(
        (item) =>
            item.statusOf(_user!.id) == ParticipantStatus.invited &&
            !item.isOverAt(now),
      )
      .toList();

  Challenge? byId(String id) => _all.where((item) => item.id == id).firstOrNull;

  int balanceOf(UserAccount user) => PointsService.balance(user, _all);

  int availableOf(UserAccount user) => PointsService.available(user, _all, now);

  int get myBalance => _user == null ? 0 : balanceOf(_user!);
  int get myAvailable => _user == null ? 0 : availableOf(_user!);
  int get myLocked =>
      _user == null ? 0 : PointsService.locked(_user!.id, _all, now);

  /// Chiamato a ogni cambio di sessione.
  void setUser(UserAccount? user, JsonBinService store) {
    final changedUser = user?.id != _user?.id;
    database = store;
    _user = user;
    if (changedUser) {
      _all = [];
      _error = null;
    }
    _notify();
  }

  Future<void> load() async {
    if (_user == null || _isLoading) return;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      _all = await database.fetchChallenges();
    } on JsonBinException catch (error) {
      _error = error.message;
    }
    _isLoading = false;
    _notify();
  }

  /// Crea la sfida. La puntata deve rispettare [PointsService.maxStakeFor].
  Future<Challenge> create({
    required ChallengeGoal goal,
    required List<ChallengeTarget> targets,
    required List<UserAccount> friends,
    required int stake,
    required Duration duration,
  }) async {
    final user = _user;
    if (user == null) throw const JsonBinException('Accedi per sfidare.');
    if (friends.isEmpty) {
      throw const JsonBinException('Scegli almeno un amico.');
    }
    if (targets.isEmpty) {
      throw const JsonBinException('Scegli almeno una tappa.');
    }
    final maxStake = PointsService.maxStakeFor(
      creatorAvailable: availableOf(user),
      inviteesAvailable: friends.map(availableOf),
    );
    if (stake < 0 || stake > maxStake) {
      throw JsonBinException('Puoi puntare al massimo $maxStake punti.');
    }
    final start = now;
    final challenge = Challenge(
      id: const Uuid().v4(),
      creatorId: user.id,
      goal: goal,
      targets: targets,
      stake: stake,
      startDate: start,
      endDate: start.add(duration),
      createdAt: start,
      participants: [
        ChallengeParticipant(
          id: user.id,
          name: user.displayName,
          status: ParticipantStatus.accepted,
        ),
        for (final friend in friends)
          ChallengeParticipant(id: friend.id, name: friend.displayName),
      ],
    );
    await database.saveChallenge(challenge);
    _put(challenge);
    return challenge;
  }

  /// Accetta o rifiuta un invito. Per accettare servono punti liberi pari
  /// alla puntata.
  Future<void> respond(Challenge challenge, {required bool accept}) async {
    final user = _user;
    if (user == null) return;
    if (accept && availableOf(user) < challenge.stake) {
      throw JsonBinException(
        'Ti servono ${challenge.stake} punti liberi per accettare: '
        'ne hai ${availableOf(user)}.',
      );
    }
    final updated = await database.updateChallenge(challenge.id, (current) {
      if (current.isSettled || current.isOverAt(now)) return null;
      return current.withStatus(
        user.id,
        accept ? ParticipantStatus.accepted : ParticipantStatus.declined,
      );
    });
    _put(updated);
  }

  /// Decreta il vincitore: conta le tappe fatte da ogni partecipante (dai
  /// profili più recenti, [profiles]) e salva il risultato una volta sola.
  Future<Challenge> settle(
    Challenge challenge,
    Map<String, UserAccount> profiles,
  ) async {
    final updated = await database.updateChallenge(challenge.id, (current) {
      if (!current.canSettleAt(now)) return null;
      return current.copyWith(
        scores: {
          for (final participant in current.accepted)
            participant.id: switch (profiles[participant.id]) {
              final profile? => PointsService.scoreFor(current, profile),
              null => 0,
            },
        },
        settledAt: now,
      );
    });
    _put(updated);
    return updated;
  }

  /// Il creatore può annullare finché nessun amico ha accettato.
  Future<void> cancel(Challenge challenge) async {
    if (challenge.creatorId != _user?.id || challenge.accepted.length > 1) {
      return;
    }
    await database.deleteChallenge(challenge.id);
    _all = _all.where((item) => item.id != challenge.id).toList();
    _notify();
  }

  void _put(Challenge challenge) {
    _all = [challenge, ..._all.where((item) => item.id != challenge.id)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _notify();
  }

  /// Come nel feed: setUser arriva durante il build del ProxyProvider.
  void _notify() => scheduleMicrotask(() {
    if (!_disposed) notifyListeners();
  });

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
