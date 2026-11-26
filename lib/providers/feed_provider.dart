import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/place.dart';
import '../models/post.dart';
import '../models/user_account.dart';
import '../services/jsonbin_service.dart';
import '../services/seed_data_service.dart';

/// Feed della modalità in uso.
///
/// - Ufficiale: solo i post degli utenti, dal database.
/// - Demo: post dimostrativi più quelli creati in Demo, solo sul telefono.
/// I post privati si vedono solo dal loro autore.
class FeedProvider extends ChangeNotifier {
  FeedProvider({required this.seed});

  final SeedDataService seed;

  JsonBinService? _database;
  UserAccount? _user;

  List<Post> _all = [];

  /// Post visibili all'utente attuale.
  List<Post> get posts => [
        for (final post in _all)
          if (!post.isPrivate || post.authorId == _user?.id) post,
      ];

  List<Place> _places = [];
  List<Place> get places => _places;

  Map<String, Post> _seedPosts = {};
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Avviso da mostrare sopra il feed; null se tutto funziona.
  String? _notice;
  String? get notice => _notice;

  /// Chiamato a ogni cambio di sessione; cambiando modalità si riparte.
  void setSession(UserAccount? user, JsonBinService database) {
    final modeChanged = user?.isDemo != _user?.isDemo ||
        !identical(database, _database);
    _user = user;
    _database = database;
    if (modeChanged) {
      _all = [];
      _notice = null;
    }
  }

  Future<void> load() async {
    final database = _database;
    if (_isLoading || database == null) return;
    final isDemo = _user?.isDemo ?? false;
    _isLoading = true;
    notifyListeners();
    _places = await seed.loadPlaces();
    _seedPosts =
        isDemo ? {for (final post in await seed.loadPosts()) post.id: post} : {};
    var stored = const <Post>[];
    try {
      stored = await database.fetchPosts();
      _notice = database.isShowingCachedData
          ? 'Sei offline: stai vedendo l’ultima copia salvata.'
          : null;
    } on JsonBinException catch (error) {
      _notice = error.message;
    }
    // Un post dimostrativo già salvato ha voti e commenti aggiornati.
    _all = {
      ..._seedPosts,
      for (final post in stored) post.id: post,
    }.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _isLoading = false;
    notifyListeners();
  }

  Post? postById(String id) => _all.where((post) => post.id == id).firstOrNull;

  Iterable<Post> postsOfPlace(String placeId) =>
      posts.where((post) => post.placeId == placeId);

  Future<void> publish(Post post) async {
    await _database!.addPost(post);
    _all = [post, ..._all];
    notifyListeners();
  }

  Future<void> delete(Post post) async {
    final user = _user;
    if (user == null || post.authorId != user.id) return;
    await _database!.deletePost(post.id, user.id);
    _all = _all.where((item) => item.id != post.id).toList();
    notifyListeners();
  }

  /// Il voto appare subito; se il salvataggio fallisce si annulla.
  Future<void> rate(Post post, UserAccount user, int? value) => _optimistic(
        post.withRating(user.id, value),
        () => _database!
            .setRating(post.id, user.id, value, seed: _seedPosts[post.id]),
      );

  Future<void> addComment(Post post, UserAccount user, String text) {
    final comment = Comment(
      id: const Uuid().v4(),
      authorId: user.id,
      authorName: user.displayName,
      text: text,
      createdAt: DateTime.now(),
    );
    return _optimistic(
      post.copyWith(comments: [...post.comments, comment]),
      () => _database!
          .addComment(post.id, comment, seed: _seedPosts[post.id]),
    );
  }

  Future<void> _optimistic(Post changed, Future<void> Function() save) async {
    final previous = postById(changed.id);
    _replace(changed);
    try {
      await save();
    } on JsonBinException {
      if (previous != null) _replace(previous);
      rethrow;
    }
  }

  void _replace(Post post) {
    _all = [for (final item in _all) item.id == post.id ? post : item];
    notifyListeners();
  }
}
