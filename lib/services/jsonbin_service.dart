import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_config.dart';
import '../core/utils/json_utils.dart';
import '../models/challenge.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../models/post.dart';
import '../models/user_account.dart';

/// Errore con un messaggio già adatto all'utente.
class JsonBinException implements Exception {
  const JsonBinException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Indirizzi e chiave dei bin; sostituibile nei test.
class JsonBinConfig {
  const JsonBinConfig({required this.accessKey, required this.binIds});

  /// Valori presi da env.json; null se incompleti (modalità demo locale).
  static JsonBinConfig? fromEnvironment() => !ApiConfig.isJsonBinConfigured
      ? null
      : JsonBinConfig(
          accessKey: ApiConfig.jsonBinAccessKey,
          binIds: {
            'users': ApiConfig.usersBinId,
            'posts': ApiConfig.postsBinId,
            'itineraries': ApiConfig.itinerariesBinId,
            // Facoltativo: senza, i posti aggiunti restano sul telefono.
            if (ApiConfig.placesBinId.isNotEmpty)
              'places': ApiConfig.placesBinId,
            // Facoltativo: senza, le sfide restano sul telefono.
            if (ApiConfig.challengesBinId.isNotEmpty)
              'challenges': ApiConfig.challengesBinId,
          },
        );

  final String accessKey;
  final Map<String, String> binIds;
}

/// Database dell'app su JSONBin.io.
///
/// Un bin è un unico documento: ogni modifica lo rilegge, lo cambia e lo
/// riscrive. Le scritture di questo telefono sono messe in coda; due telefoni
/// nello stesso istante possono invece sovrascriversi, perché JSONBin non
/// offre transazioni. È il limite principale del prototipo.
///
/// - Con le chiavi: si lavora in rete. Se la lettura fallisce si usa l'ultima
///   copia locale; se fallisce la scrittura si segnala l'errore.
/// - Senza chiavi: si lavora solo sul dispositivo (modalità demo).
class JsonBinService {
  JsonBinService({
    http.Client? client,
    JsonBinConfig? config,
    bool useEnvironment = true,
    this.namespace,
  }) : _client = client ?? http.Client(),
       _config =
           config ?? (useEnvironment ? JsonBinConfig.fromEnvironment() : null);

  static const _timeout = Duration(seconds: 12);

  final http.Client _client;
  final JsonBinConfig? _config;
  final Map<String, Future<void>> _queues = {};

  /// Prefisso della copia sul telefono: separa, per esempio, i dati della
  /// modalità Demo da quelli ufficiali.
  final String? namespace;

  bool get isLocalOnly => _config == null;

  /// Configurazione per una raccolta; null se il suo bin non esiste.
  JsonBinConfig? _configFor(String collection) =>
      _config?.binIds.containsKey(collection) ?? false ? _config : null;

  /// Vero se l'ultima lettura viene dalla copia locale per un problema di rete.
  bool get isShowingCachedData => _isShowingCachedData;
  bool _isShowingCachedData = false;

  /// Verifica la lettura dei tre bin; null se funziona.
  Future<String?> check() async {
    final config = _config;
    if (config == null) return 'Non configurato: dati solo sul telefono';
    for (final collection in config.binIds.keys) {
      try {
        await _readRemote(config, collection);
      } on JsonBinException catch (error) {
        return '$collection: ${error.message}';
      }
    }
    return null;
  }

  // --- Account -------------------------------------------------------------

  Future<UserAccount?> fetchUser(String id) async {
    for (final item in await _read('users')) {
      if (item['id'] == id) return UserAccount.fromJson(item);
    }
    return null;
  }

  /// Tutti i profili: servono per follower, amici e autori messinesi.
  Future<List<UserAccount>> fetchUsers() async =>
      (await _read('users'))
          .map(UserAccount.fromJson)
          .where((user) => user.id.isNotEmpty)
          .toList();

  Future<void> saveUser(UserAccount user) =>
      _upsert('users', user.toRemoteJson());

  // --- Post e commenti -----------------------------------------------------

  /// Dal più recente al più vecchio.
  Future<List<Post>> fetchPosts() async =>
      (await _read('posts')).map(Post.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> addPost(Post post) => _upsert('posts', post.toJson());

  /// [seed]: post dimostrativo da creare se non è ancora nel database.
  Future<void> addComment(String postId, Comment comment, {Post? seed}) =>
      _updatePost(
        postId,
        (post) => post.copyWith(
          comments: [
            ...post.comments.where((item) => item.id != comment.id),
            comment,
          ],
        ),
        seed,
      );

  /// Gradimento da 1 a 5; null lo toglie.
  Future<void> setRating(
    String postId,
    String userId,
    int? value, {
    Post? seed,
  }) => _updatePost(postId, (post) => post.withRating(userId, value), seed);

  /// Amministratore: elimina un post qualsiasi.
  Future<void> deleteAnyPost(String postId) => _modify(
    'posts',
    (items) => items.removeWhere((item) => item['id'] == postId),
  );

  /// Amministratore: toglie i post della vecchia demo (autori "demo-" o id
  /// "seed-"). Restituisce quanti ne ha eliminati.
  Future<int> purgeDemoPosts() async {
    var removed = 0;
    await _modify('posts', (items) {
      final before = items.length;
      items.removeWhere(
        (item) =>
            '${item['authorId']}'.startsWith('demo-') ||
            '${item['id']}'.startsWith('seed-'),
      );
      removed = before - items.length;
    });
    return removed;
  }

  /// Elimina un post, ma solo se è dell'autore indicato.
  Future<void> deletePost(String postId, String authorId) => _modify(
    'posts',
    (items) => items.removeWhere(
      (item) => item['id'] == postId && item['authorId'] == authorId,
    ),
  );

  Future<void> _updatePost(String id, Post Function(Post) change, Post? seed) =>
      _modify('posts', (items) {
        final index = items.indexWhere((item) => item['id'] == id);
        if (index >= 0) {
          items[index] = change(Post.fromJson(items[index])).toJson();
        } else if (seed != null) {
          items.add(change(seed).toJson());
        } else {
          throw const JsonBinException('Questo post non esiste più.');
        }
      });

  // --- Posti aggiunti dagli utenti ---

  Future<List<Place>> fetchPlaces() async =>
      (await _read('places')).map(Place.fromJson).toList();

  Future<void> addPlace(Place place) => _upsert('places', place.toJson());

  // --- Itinerari -----------------------------------------------------------

  Future<List<Itinerary>> fetchItineraries(String ownerId) async =>
      (await _read('itineraries'))
          .where((item) => item['ownerId'] == ownerId)
          .map(Itinerary.fromJson)
          .toList()
        ..sort((a, b) => a.startDate.compareTo(b.startDate));

  Future<void> saveItinerary(Itinerary itinerary) =>
      _upsert('itineraries', itinerary.toJson());

  Future<void> deleteItinerary(String id) => _modify(
    'itineraries',
    (items) => items.removeWhere((item) => item['id'] == id),
  );

  // --- Sfide tra amici -----------------------------------------------------

  /// Vero se le sfide sono condivise tra telefoni (bin configurato).
  bool get sharesChallenges => _configFor('challenges') != null;

  Future<List<Challenge>> fetchChallenges() async =>
      (await _read('challenges')).map(Challenge.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> saveChallenge(Challenge challenge) =>
      _upsert('challenges', challenge.toJson());

  /// Modifica una sfida leggendo la versione più recente: due amici che
  /// rispondono insieme non si sovrascrivono. [change] restituisce null se
  /// non c'è niente da cambiare (per esempio: risultato già deciso).
  Future<Challenge> updateChallenge(
    String id,
    Challenge? Function(Challenge) change,
  ) async {
    Challenge? result;
    await _modify('challenges', (items) {
      final index = items.indexWhere((item) => item['id'] == id);
      if (index < 0) {
        throw const JsonBinException('Questa sfida non esiste più.');
      }
      final current = Challenge.fromJson(items[index]);
      final changed = change(current);
      result = changed ?? current;
      if (changed != null) items[index] = changed.toJson();
    });
    return result!;
  }

  Future<void> deleteChallenge(String id) => _modify(
    'challenges',
    (items) => items.removeWhere((item) => item['id'] == id),
  );

  // --- Privacy (GDPR) ------------------------------------------------------

  /// Diritto alla cancellazione: elimina tutto ciò che riguarda l'utente.
  Future<void> deleteUserData(String userId) async {
    await _modify(
      'itineraries',
      (items) => items.removeWhere((item) => item['ownerId'] == userId),
    );
    await _modify('posts', (items) {
      items.removeWhere((item) => item['authorId'] == userId);
      for (var i = 0; i < items.length; i++) {
        final post = Post.fromJson(items[i]);
        items[i] = post
            .copyWith(
              ratings: {...post.ratings}..remove(userId),
              comments: post.comments
                  .where((comment) => comment.authorId != userId)
                  .toList(),
            )
            .toJson();
      }
    });
    await _modify(
      'challenges',
      (items) => items.removeWhere((item) => item['creatorId'] == userId),
    );
    await _modify(
      'users',
      (items) => items.removeWhere((item) => item['id'] == userId),
    );
  }

  // --- Operazioni di base --------------------------------------------------

  Future<void> _upsert(String collection, JsonMap value) =>
      _modify(collection, (items) {
        final index = items.indexWhere((item) => item['id'] == value['id']);
        if (index < 0) {
          items.add(value);
        } else {
          items[index] = value;
        }
      });

  Future<List<JsonMap>> _read(String collection) async {
    final config = _configFor(collection);
    if (config == null) return _readLocal(collection);
    try {
      final items = await _readRemote(config, collection);
      _isShowingCachedData = false;
      await _writeLocal(collection, items);
      return items;
    } on JsonBinException {
      if (!await _hasLocal(collection)) rethrow;
      _isShowingCachedData = true;
      return _readLocal(collection);
    }
  }

  /// Accoda la modifica dopo le precedenti sulla stessa raccolta.
  Future<void> _modify(String collection, void Function(List<JsonMap>) change) {
    final result = (_queues[collection] ?? Future<void>.value()).then(
      (_) => _modifyNow(collection, change),
    );
    // Un errore non deve bloccare le modifiche successive in coda.
    _queues[collection] = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _modifyNow(
    String collection,
    void Function(List<JsonMap>) change,
  ) async {
    final config = _configFor(collection);
    if (config == null) {
      final items = await _readLocal(collection);
      change(items);
      return _writeLocal(collection, items);
    }
    // Mai partire dalla copia locale: cancellerebbe i dati degli altri.
    final items = await _readRemote(config, collection);
    change(items);
    await _writeRemote(config, collection, items);
    await _writeLocal(collection, items);
  }

  // --- Rete ----------------------------------------------------------------

  Future<List<JsonMap>> _readRemote(
    JsonBinConfig config,
    String collection,
  ) async {
    final id = config.binIds[collection];
    final response = await _send(
      () => _client.get(
        Uri.parse('${ApiConfig.jsonBinBaseUrl}/b/$id/latest'),
        headers: {'X-Access-Key': config.accessKey, 'X-Bin-Meta': 'false'},
      ),
    );
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    // Se il bin non ha la forma attesa ci si ferma, per non sovrascriverlo.
    if (body is! JsonMap || body[collection] is! List) {
      throw const JsonBinException('Il database ha un formato inatteso.');
    }
    return readList(body, collection, (item) => item);
  }

  Future<void> _writeRemote(
    JsonBinConfig config,
    String collection,
    List<JsonMap> items,
  ) async {
    final id = config.binIds[collection];
    await _send(
      () => _client.put(
        Uri.parse('${ApiConfig.jsonBinBaseUrl}/b/$id'),
        headers: {
          'Content-Type': 'application/json',
          'X-Access-Key': config.accessKey,
          'X-Bin-Versioning': 'false',
        },
        body: jsonEncode({collection: items}),
      ),
    );
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call().timeout(_timeout);
    } on TimeoutException {
      throw const JsonBinException('Il database non risponde. Riprova.');
    } on Exception {
      throw const JsonBinException('Connessione assente o instabile.');
    }
    if (response.statusCode == 200) return response;
    throw JsonBinException(switch (response.statusCode) {
      401 || 403 => 'Accesso al database negato o richieste esaurite.',
      404 => 'Database non trovato: controlla gli ID dei bin.',
      429 => 'Troppe richieste: attendi qualche secondo.',
      _ => 'Errore del database (${response.statusCode}).',
    });
  }

  // --- Copia sul dispositivo -----------------------------------------------

  String _localKey(String collection) => namespace != null
      ? '${namespace}_$collection'
      : _configFor(collection) == null
      ? 'local_$collection'
      : 'cache_$collection';

  Future<bool> _hasLocal(String collection) async =>
      (await SharedPreferences.getInstance()).containsKey(
        _localKey(collection),
      );

  Future<List<JsonMap>> _readLocal(String collection) async {
    final preferences = await SharedPreferences.getInstance();
    final text = preferences.getString(_localKey(collection));
    if (text == null) return [];
    try {
      return readList({'items': jsonDecode(text)}, 'items', (item) => item);
    } on FormatException {
      return [];
    }
  }

  Future<void> _writeLocal(String collection, List<JsonMap> items) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_localKey(collection), jsonEncode(items));
  }
}
