import 'package:material_ui/material_ui.dart';

import '../core/utils/json_utils.dart';

/// Obiettivo della sfida: chi visita più posti o partecipa a più eventi tra
/// quelli concordati.
enum ChallengeGoal {
  places('Più posti visitati', 'posti', Icons.place_outlined),
  events('Più eventi', 'eventi', Icons.event_available_outlined);

  const ChallengeGoal(this.label, this.unit, this.icon);

  final String label;
  final String unit;
  final IconData icon;
}

enum ParticipantStatus {
  invited('Invitato'),
  accepted('Partecipa'),
  declined('Ha rifiutato');

  const ParticipantStatus(this.label);

  final String label;
}

class ChallengeParticipant {
  const ChallengeParticipant({
    required this.id,
    required this.name,
    this.status = ParticipantStatus.invited,
  });

  final String id;
  final String name;
  final ParticipantStatus status;

  factory ChallengeParticipant.fromJson(JsonMap json) => ChallengeParticipant(
    id: readString(json, 'id'),
    name: readString(json, 'name', 'Utente'),
    status:
        ParticipantStatus.values.asNameMap()[json['status']] ??
        ParticipantStatus.invited,
  );

  JsonMap toJson() => {'id': id, 'name': name, 'status': status.name};

  ChallengeParticipant withStatus(ParticipantStatus status) =>
      ChallengeParticipant(id: id, name: name, status: status);
}

/// Una tappa concordata: posto o evento, con il nome da mostrare.
class ChallengeTarget {
  const ChallengeTarget(this.id, this.title);

  final String id;
  final String title;

  factory ChallengeTarget.fromJson(JsonMap json) =>
      ChallengeTarget(readString(json, 'id'), readString(json, 'title'));

  JsonMap toJson() => {'id': id, 'title': title};
}

/// "Sfida i tuoi amici": chi crea la sfida punta dei punti; ogni amico che
/// accetta punta la stessa cifra. Alla fine chi ha fatto di più tra le tappe
/// concordate vince il piatto.
class Challenge {
  const Challenge({
    required this.id,
    required this.creatorId,
    required this.goal,
    required this.targets,
    required this.stake,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
    required this.participants,
    this.scores = const {},
    this.settledAt,
  });

  final String id;
  final String creatorId;
  final ChallengeGoal goal;
  final List<ChallengeTarget> targets;

  /// Punti puntati da ciascun partecipante.
  final int stake;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime createdAt;

  /// Tutti i partecipanti, creatore compreso (sempre "accepted").
  final List<ChallengeParticipant> participants;

  /// Tappe fatte da ognuno, salvate quando la sfida viene decisa.
  final Map<String, int> scores;
  final DateTime? settledAt;

  bool get isSettled => settledAt != null;

  String get creatorName =>
      participantById(creatorId)?.name ?? participants.first.name;

  String get title => '${goal.label}: ${targets.length} ${goal.unit} in gara';

  ChallengeParticipant? participantById(String id) =>
      participants.where((item) => item.id == id).firstOrNull;

  ParticipantStatus? statusOf(String userId) => participantById(userId)?.status;

  List<ChallengeParticipant> get accepted => participants
      .where((item) => item.status == ParticipantStatus.accepted)
      .toList();

  /// Punti in palio: la puntata di ogni partecipante che ha accettato.
  int get pot => stake * accepted.length;

  bool isRunningAt(DateTime now) =>
      !isSettled && !now.isBefore(startDate) && !now.isAfter(endDate);

  bool isOverAt(DateTime now) => now.isAfter(endDate);

  /// Una sfida si decide quando è finita e qualcuno ha accettato oltre al
  /// creatore.
  bool canSettleAt(DateTime now) =>
      !isSettled && isOverAt(now) && accepted.length > 1;

  /// Vincitori: chi ha il punteggio più alto, se maggiore di zero. Se tutti
  /// pareggiano nessuno vince e nessuno perde.
  Set<String> get winners {
    if (!isSettled) return const {};
    final ids = accepted.map((item) => item.id).toList();
    if (ids.length < 2) return const {};
    final best = ids.map((id) => scores[id] ?? 0).fold(0, _max);
    if (best == 0) return const {};
    final top = ids.where((id) => (scores[id] ?? 0) == best).toSet();
    return top.length == ids.length ? const {} : top;
  }

  /// Punti guadagnati (positivi) o persi (negativi) da [userId] con questa
  /// sfida. Il piatto si divide tra i vincitori (arrotondato per difetto).
  int netFor(String userId) {
    if (!isSettled || statusOf(userId) != ParticipantStatus.accepted) return 0;
    final winners = this.winners;
    if (winners.isEmpty) return 0;
    if (!winners.contains(userId)) return -stake;
    return pot ~/ winners.length - stake;
  }

  factory Challenge.fromJson(JsonMap json) => Challenge(
    id: readString(json, 'id'),
    creatorId: readString(json, 'creatorId'),
    goal:
        ChallengeGoal.values.asNameMap()[json['goal']] ?? ChallengeGoal.places,
    targets: [
      for (final item in (json['targets'] as List?) ?? const [])
        if (item is JsonMap) ChallengeTarget.fromJson(item),
    ],
    stake: readInt(json, 'stake'),
    startDate: readDate(json, 'startDate'),
    endDate: readDate(json, 'endDate'),
    createdAt: readDate(json, 'createdAt'),
    participants: [
      for (final item in (json['participants'] as List?) ?? const [])
        if (item is JsonMap) ChallengeParticipant.fromJson(item),
    ],
    scores: {
      for (final entry in readMap(json, 'scores').entries)
        if (entry.value is num) entry.key: (entry.value as num).round(),
    },
    settledAt: readNullableDate(json, 'settledAt'),
  );

  JsonMap toJson() => {
    'id': id,
    'creatorId': creatorId,
    'goal': goal.name,
    'targets': [for (final target in targets) target.toJson()],
    'stake': stake,
    'startDate': writeDate(startDate),
    'endDate': writeDate(endDate),
    'createdAt': writeDate(createdAt),
    'participants': [for (final item in participants) item.toJson()],
    'scores': scores,
    'settledAt': settledAt == null ? null : writeDate(settledAt!),
  };

  Challenge copyWith({
    List<ChallengeParticipant>? participants,
    Map<String, int>? scores,
    DateTime? settledAt,
  }) => Challenge(
    id: id,
    creatorId: creatorId,
    goal: goal,
    targets: targets,
    stake: stake,
    startDate: startDate,
    endDate: endDate,
    createdAt: createdAt,
    participants: participants ?? this.participants,
    scores: scores ?? this.scores,
    settledAt: settledAt ?? this.settledAt,
  );

  /// Cambia lo stato di un partecipante.
  Challenge withStatus(String userId, ParticipantStatus status) => copyWith(
    participants: [
      for (final item in participants)
        item.id == userId ? item.withStatus(status) : item,
    ],
  );
}

int _max(int a, int b) => a > b ? a : b;
