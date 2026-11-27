import 'package:flutter/foundation.dart';

import '../models/event.dart';
import '../models/interest.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../models/user_account.dart';
import '../services/jsonbin_service.dart';
import '../services/notification_service.dart';

/// Tappa consigliata e il motivo, da mostrare all'utente.
typedef Suggestion = ({ItineraryStop stop, String reason});

/// "Programma Avventura": itinerari dell'utente, promemoria e Ricordi.
class AdventureProvider extends ChangeNotifier {
  AdventureProvider({required this.database, required this.notifications});

  /// Cambia con la modalità: Demo sul telefono, ufficiale su JSONBin.
  JsonBinService database;
  final NotificationService notifications;

  String? _ownerId;
  List<Itinerary> _all = [];

  /// Avventure in programma, dalla più vicina.
  List<Itinerary> get itineraries =>
      _all.where((item) => !item.isMemory).toList();

  /// Avventure concluse, dalla più recente.
  List<Itinerary> get memories =>
      _all.where((item) => item.isMemory).toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Itinerary? byId(String id) => _all.where((item) => item.id == id).firstOrNull;

  /// Chiamato a ogni cambio di sessione.
  void setUser(UserAccount? user, JsonBinService store) {
    database = store;
    if (user?.id == _ownerId) return;
    final hadUser = _ownerId != null;
    _ownerId = user?.id;
    _all = [];
    _error = null;
    if (hadUser) notifications.cancelAll();
  }

  Future<void> load() async {
    final owner = _ownerId;
    if (owner == null || _isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final loaded = await database.fetchItineraries(owner);
      if (owner == _ownerId) {
        _all = loaded;
        // Ripristina i promemoria, per esempio su un telefono nuovo.
        for (final itinerary in itineraries) {
          await notifications.schedule(itinerary, askPermission: false);
        }
      }
    } on JsonBinException catch (error) {
      _error = error.message;
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Salva e programma il promemoria.
  Future<ReminderResult> save(Itinerary itinerary) async {
    await database.saveItinerary(itinerary);
    _put(itinerary);
    return notifications.schedule(itinerary);
  }

  Future<void> delete(Itinerary itinerary) async {
    await database.deleteItinerary(itinerary.id);
    await notifications.cancel(itinerary);
    _all = _all.where((item) => item.id != itinerary.id).toList();
    notifyListeners();
  }

  /// Aggiunge una tappa, se non è già presente.
  Future<void> addStop(Itinerary itinerary, ItineraryStop stop) async {
    if (itinerary.stops.any((item) => item.refId == stop.refId)) return;
    await save(itinerary.copyWith(stops: [...itinerary.stops, stop]));
  }

  /// Spunta o toglie la spunta. Appare subito; se il salvataggio fallisce
  /// torna com'era.
  Future<void> setDone(String itineraryId, String refId, bool isDone) async {
    final current = byId(itineraryId);
    if (current == null) return;
    _put(_withDone(current, refId, isDone));
    try {
      await database.saveItinerary(byId(itineraryId)!);
    } on JsonBinException {
      final latest = byId(itineraryId);
      // Solo questa spunta: altre, nel frattempo, possono essere riuscite.
      if (latest != null) _put(_withDone(latest, refId, !isDone));
      rethrow;
    }
  }

  /// Conclude l'avventura: nei Ricordi vanno le tappe fatte e, tra le altre,
  /// solo quelle che l'utente ha scelto di tenere ([keepUndone]).
  Future<void> complete(Itinerary itinerary, Set<String> keepUndone) async {
    final memory = itinerary.copyWith(
      stops: itinerary.stops
          .where((stop) => stop.isDone || keepUndone.contains(stop.refId))
          .toList(),
      completedAt: DateTime.now(),
    );
    await database.saveItinerary(memory);
    _put(memory);
    await notifications.cancel(itinerary);
  }

  static Itinerary _withDone(Itinerary itinerary, String refId, bool isDone) =>
      itinerary.copyWith(
        stops: [
          for (final stop in itinerary.stops)
            stop.refId == refId ? stop.copyWith(isDone: isDone) : stop,
        ],
      );

  void _put(Itinerary itinerary) {
    _all = [..._all.where((item) => item.id != itinerary.id), itinerary]
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    notifyListeners();
  }

  /// Tappe coerenti con gli interessi: prima quelle con più interessi in
  /// comune. Gli eventi si propongono solo se cadono nelle date scelte.
  static List<Suggestion> suggest({
    required Set<Interest> interests,
    required List<Place> places,
    required List<Event> events,
    required List<ItineraryStop> current,
    required DateTime start,
    required DateTime end,
    int limit = 6,
  }) {
    final used = {for (final stop in current) stop.refId};
    final lastMoment = DateTime(end.year, end.month, end.day + 1);
    final scored = <(int, Suggestion)>[];

    void consider(
      String id,
      String title,
      StopType type,
      Set<Interest> topics,
      String text,
      String prefix,
    ) {
      final common = Interest.matching(
        user: interests,
        topics: topics,
        text: text,
      );
      if (common.isEmpty || used.contains(id)) return;
      scored.add((
        common.length,
        (
          stop: ItineraryStop(
            type: type,
            refId: id,
            title: title,
            isSuggested: true,
          ),
          reason: prefix + common.map((item) => item.label).join(', '),
        ),
      ));
    }

    for (final event in events) {
      if (event.endDate.isBefore(start) ||
          !event.startDate.isBefore(lastMoment)) {
        continue;
      }
      final demo = event.isDemo ? 'demo, ' : '';
      consider(
        event.id,
        event.title,
        StopType.event,
        event.interests,
        '${event.title} ${event.description}',
        'Evento ($demo${event.startDate.day}/${event.startDate.month}) · ',
      );
    }
    for (final place in places) {
      consider(
        place.id,
        place.fullName,
        StopType.place,
        place.interests,
        '${place.name} ${place.overview} ${place.aliases.join(' ')}',
        '',
      );
    }
    // Ordinamento stabile: a parità restano prima gli eventi.
    final indexed = scored.indexed.toList()
      ..sort((a, b) {
        final byScore = b.$2.$1.compareTo(a.$2.$1);
        return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
      });
    return [for (final item in indexed.take(limit)) item.$2.$2];
  }
}
