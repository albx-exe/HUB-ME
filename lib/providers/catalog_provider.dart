import 'package:flutter/foundation.dart';

import '../models/event.dart';
import '../models/interest.dart';
import '../models/place.dart';
import '../services/seed_data_service.dart';

/// Catalogo di luoghi ed eventi.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider(this._seed) {
    _load();
  }

  final SeedDataService _seed;

  List<Place> _places = [];
  List<Place> get places => _places;

  List<Event> _events = [];
  List<Event> get events => _events;

  Future<void> _load() async {
    _places = await _seed.loadPlaces();
    _events = await _seed.loadEvents();
    notifyListeners();
  }

  Place? placeById(String id) =>
      _places.where((place) => place.id == id).firstOrNull;

  Event? eventById(String id) =>
      _events.where((event) => event.id == id).firstOrNull;

  /// Comuni con almeno un evento, per il filtro.
  List<String> get eventMunicipalities =>
      {for (final event in _events) event.municipality}.toList()..sort();

  /// Argomenti presenti tra gli eventi, per il filtro.
  List<Interest> get eventInterests =>
      {for (final event in _events) ...event.interests}.toList()
        ..sort((a, b) => a.label.compareTo(b.label));

  /// [municipality] null = tutta la provincia; [interests] vuoto = tutti.
  List<Event> filterEvents({
    required bool past,
    required DateTime now,
    String? municipality,
    Set<Interest> interests = const {},
  }) =>
      _events
          .where((event) =>
              event.isPastAt(now) == past &&
              (municipality == null || event.municipality == municipality) &&
              (interests.isEmpty ||
                  event.interests.any(interests.contains)))
          .toList()
        ..sort((a, b) => past
            ? b.startDate.compareTo(a.startDate)
            : a.startDate.compareTo(b.startDate));

  /// Edizioni concluse dello stesso evento, dalla più recente.
  List<Event> previousEditions(Event event, DateTime now) =>
      event.seriesId == null
          ? []
          : (_events
              .where((other) =>
                  other.seriesId == event.seriesId &&
                  other.id != event.id &&
                  other.isPastAt(now))
              .toList()
            ..sort((a, b) => b.startDate.compareTo(a.startDate)));
}
