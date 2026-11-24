import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/place.dart';
import '../models/post.dart';
import '../models/user_account.dart';
import '../services/jsonbin_service.dart';
import '../services/seed_data_service.dart';

/// Feed: post del database uniti a quelli dimostrativi inclusi nell'app.
class FeedProvider extends ChangeNotifier {
  FeedProvider({required this.database, required this.seed});

  final JsonBinService database;
  final SeedDataService seed;

  List<Post> _posts = [];
  List<Post> get posts => _posts;

  List<Place> _places = [];
  List<Place> get places => _places;

  Map<String, Post> _seedPosts = {};
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Avviso da mostrare sopra il feed; null se tutto funziona.
  String? _notice;
  String? get notice => _notice;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();
    _places = await seed.loadPlaces();
    _seedPosts = {for (final post in await seed.loadPosts()) post.id: post};
    var remote = const <Post>[];
    try {
      remote = await database.fetchPosts();
      _notice = database.isShowingCachedData
          ? 'Sei offline: stai vedendo l’ultima copia salvata.'
          : null;
    } on JsonBinException catch (error) {
      _notice = error.message;
    }
    // Un post dimostrativo già nel database ha commenti e "mi piace" aggiornati.
    _posts = {
      ..._seedPosts,
      for (final post in remote) post.id: post,
    }.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _isLoading = false;
    notifyListeners();
  }

  Post? postById(String id) =>
      _posts.where((post) => post.id == id).firstOrNull;

  Iterable<Post> postsOfPlace(String placeId) =>
      _posts.where((post) => post.placeId == placeId);

  Future<void> publish(Post post) async {
    await database.addPost(post);
    _posts = [post, ..._posts];
    notifyListeners();
  }

  /// Il "mi piace" appare subito; se il salvataggio fallisce si annulla.
  Future<void> toggleLike(Post post, UserAccount user) => _optimistic(
        post.copyWith(
          likedBy: post.likedBy.contains(user.id)
              ? post.likedBy.difference({user.id})
              : {...post.likedBy, user.id},
        ),
        () => database.toggleLike(post.id, user.id, seed: _seedPosts[post.id]),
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
      () =>
          database.addComment(post.id, comment, seed: _seedPosts[post.id]),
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
    _posts = [for (final item in _posts) item.id == post.id ? post : item];
    notifyListeners();
  }
}
