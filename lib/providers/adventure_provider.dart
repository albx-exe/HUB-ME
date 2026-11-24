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

/// "Programma Avventura": itinerari dell'utente e relativi promemoria.
class AdventureProvider extends ChangeNotifier {
  AdventureProvider({required this.database, required this.notifications});

  final JsonBinService database;
  final NotificationService notifications;

  String? _ownerId;
  List<Itinerary> _itineraries = [];
  List<Itinerary> get itineraries => _itineraries;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  /// Chiamato a ogni cambio di sessione.
  void setUser(UserAccount? user) {
    if (user?.id == _ownerId) return;
    final hadUser = _ownerId != null;
    _ownerId = user?.id;
    _itineraries = [];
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
        _itineraries = loaded;
        // Ripristina i promemoria, per esempio su un telefono nuovo.
        for (final itinerary in loaded) {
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
    _itineraries = [
      ..._itineraries.where((item) => item.id != itinerary.id),
      itinerary,
    ]..sort((a, b) => a.startDate.compareTo(b.startDate));
    notifyListeners();
    return notifications.schedule(itinerary);
  }

  Future<void> delete(Itinerary itinerary) async {
    await database.deleteItinerary(itinerary.id);
    await notifications.cancel(itinerary);
    _itineraries =
        _itineraries.where((item) => item.id != itinerary.id).toList();
    notifyListeners();
  }

  /// Aggiunge una tappa, se non è già presente.
  Future<void> addStop(Itinerary itinerary, ItineraryStop stop) async {
    if (itinerary.stops.any((item) => item.refId == stop.refId)) return;
    await save(itinerary.copyWith(stops: [...itinerary.stops, stop]));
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

    void consider(String id, String title, StopType type,
        Set<Interest> matching, String prefix) {
      final common = matching.intersection(interests);
      if (common.isEmpty || used.contains(id)) return;
      scored.add((
        common.length,
        (
          stop: ItineraryStop(
              type: type, refId: id, title: title, isSuggested: true),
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
      consider(event.id, event.title, StopType.event, event.interests,
          'Evento ($demo${formatDay(event.startDate)}) · ');
    }
    for (final place in places) {
      consider(
          place.id, place.fullName, StopType.place, place.interests, '');
    }
    // Ordinamento stabile: a parità restano prima gli eventi.
    final indexed = scored.indexed.toList()
      ..sort((a, b) {
        final byScore = b.$2.$1.compareTo(a.$2.$1);
        return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
      });
    return [for (final item in indexed.take(limit)) item.$2.$2];
  }

  static String formatDay(DateTime date) => '${date.day}/${date.month}';
}
