import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event.dart';
import '../models/interest.dart';
import '../models/place.dart';
import '../core/constants/territory.dart';
import '../services/jsonbin_service.dart';
import '../services/seed_data_service.dart';

/// Catalogo di luoghi ed eventi.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider(this._seed) {
    _load();
  }

  final SeedDataService _seed;

  List<Place> _seedPlaces = [];
  List<Place> _userPlaces = [];

  /// Luoghi del catalogo più quelli aggiunti dagli utenti.
  List<Place> get places => [..._seedPlaces, ..._userPlaces];

  JsonBinService? _database;

  /// Chiamato a ogni cambio di sessione.
  void setDatabase(JsonBinService database) {
    if (identical(database, _database)) return;
    _database = database;
    loadUserPlaces();
  }

  Future<void> loadUserPlaces() async {
    final database = _database;
    if (database == null) return;
    try {
      _userPlaces = await database.fetchPlaces();
      notifyListeners();
    } on JsonBinException {
      // Senza rete restano i luoghi del catalogo.
    }
  }

  Future<void> addPlace(Place place) async {
    await _database!.addPlace(place);
    _userPlaces = [..._userPlaces.where((item) => item.id != place.id), place];
    notifyListeners();
  }

  List<Event> _events = [];
  List<Event> get events => _events;

  static const _hiddenKey = 'hidden_places';

  /// Luoghi che l'utente ha scelto di non vedere nella sezione Posti.
  Set<String> _hidden = {};
  Set<String> get hiddenIds => _hidden;

  Future<void> toggleHidden(String placeId) async {
    _hidden = _hidden.contains(placeId)
        ? (_hidden.difference({placeId}))
        : {..._hidden, placeId};
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_hiddenKey, _hidden.toList());
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    _hidden = (preferences.getStringList(_hiddenKey) ?? []).toSet();
    _seedPlaces = await _seed.loadPlaces();
    _events = await _seed.loadEvents();
    notifyListeners();
  }

  Place? placeById(String id) =>
      places.where((place) => place.id == id).firstOrNull;

  Event? eventById(String id) =>
      _events.where((event) => event.id == id).firstOrNull;

  /// Comuni e località della provincia, per il filtro.
  List<String> get eventMunicipalities => provinceAreas;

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
          .where(
            (event) =>
                event.isPastAt(now) == past &&
                (municipality == null ||
                    inArea(
                      municipality,
                      municipality: event.municipality,
                      text: '${event.title} ${event.venue}',
                    )) &&
                (interests.isEmpty || event.interests.any(interests.contains)),
          )
          .toList()
        ..sort(
          (a, b) => past
              ? b.startDate.compareTo(a.startDate)
              : a.startDate.compareTo(b.startDate),
        );

  /// Edizioni concluse dello stesso evento, dalla più recente.
  List<Event> previousEditions(Event event, DateTime now) =>
      event.seriesId == null
      ? []
      : (_events
            .where(
              (other) =>
                  other.seriesId == event.seriesId &&
                  other.id != event.id &&
                  other.isPastAt(now),
            )
            .toList()
          ..sort((a, b) => b.startDate.compareTo(a.startDate)));
}
