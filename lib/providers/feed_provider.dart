import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/place.dart';
import '../models/post.dart';
import '../models/user_account.dart';
import '../services/jsonbin_service.dart';
import '../services/local_favorites.dart';
import '../services/seed_data_service.dart';

/// Feed della modalità in uso.
///
/// Solo i post degli utenti, dal database. I post privati si vedono solo dal loro autore.
class FeedProvider extends ChangeNotifier {
  FeedProvider({required this.seed});

  final SeedDataService seed;

  JsonBinService? _database;
  UserAccount? _user;

  List<Post> _all = [];

  /// Profili letti dal database: follower, amici e autori messinesi.
  Map<String, UserAccount> _users = {};

  /// Profilo di un utente; per l'utente attuale, la versione più recente.
  UserAccount? userById(String id) => id == _user?.id ? _user : _users[id];

  /// Tutti i profili noti, con quello dell'utente attuale aggiornato.
  Iterable<UserAccount> get _allUsers => [
    ..._users.values.where((user) => user.id != _user?.id),
    ?_user,
  ];

  /// Rapporto tra l'utente attuale e [otherId].
  Relation relationTo(String otherId) {
    final me = _user;
    if (me == null || otherId == me.id) return Relation.none;
    final iFollow = me.following.contains(otherId);
    final followsMe = _users[otherId]?.following.contains(me.id) ?? false;
    return switch ((iFollow, followsMe)) {
      (true, true) => Relation.friend,
      (true, false) => Relation.following,
      (false, true) => Relation.follower,
      (false, false) => Relation.none,
    };
  }

  /// Chi segue [userId].
  List<UserAccount> followersOf(String userId) => [
    for (final user in _allUsers)
      if (user.id != userId && user.following.contains(userId)) user,
  ];

  /// Quanti seguono [userId].
  int followerCount(String userId) => followersOf(userId).length;

  /// Utenti seguiti dall'utente attuale (con il profilo, se è noto).
  List<UserAccount> get followingProfiles => [
    for (final id in _user?.following ?? const <String>{}) ?_users[id],
  ];

  /// Seguiti che ricambiano: gli amici dell'utente attuale.
  List<UserAccount> get friends => followingProfiles
      .where((user) => relationTo(user.id) == Relation.friend)
      .toList();

  /// Profili segnati come messinesi.
  Set<String> get localUserIds => {
    for (final user in _allUsers)
      if (user.isLocal) user.id,
  };

  /// "I preferiti dai Messinesi" tra i [places] indicati.
  List<LocalFavorite> localFavorites(List<Place> places) => rankLocalFavorites(
    places: places,
    posts: _all.where((post) => !post.isDraft).toList(),
    localUserIds: localUserIds,
  );

  /// Regola di visibilità: le bozze solo all'autore (e non nel feed), i post
  /// "solo amici" all'autore e a chi ha con lui un follow reciproco.
  bool canSee(Post post) {
    final me = _user?.id;
    if (post.isDraft) return false;
    if (!post.isPrivate || post.authorId == me) return true;
    return relationTo(post.authorId) == Relation.friend;
  }

  /// Bozze dell'utente attuale, dalla più recente.
  List<Post> get myDrafts => [
    for (final post in _all)
      if (post.isDraft && post.authorId == _user?.id) post,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Post visibili all'utente: prima quelli degli amici, poi dei seguiti,
  /// poi della community, ciascun gruppo dal più recente.
  List<Post> get posts {
    final visible = _all.where(canSee).toList();
    int rank(Post post) => switch (relationTo(post.authorId)) {
      Relation.friend => 0,
      Relation.following => 1,
      _ => 2,
    };
    return [
      for (final group in [0, 1, 2])
        ...visible.where((post) => rank(post) == group),
    ];
  }

  /// Post pubblici di un utente, per la sua pagina profilo.
  List<Post> postsBy(String userId) =>
      posts.where((post) => post.authorId == userId).toList();

  /// Amministratore: elimina qualsiasi post.
  Future<void> adminDelete(Post post) async {
    await _database!.deleteAnyPost(post.id);
    _all = _all.where((item) => item.id != post.id).toList();
    notifyListeners();
  }

  /// Amministratore: rimuove i residui della vecchia demo.
  Future<int> purgeDemo() async {
    final removed = await _database!.purgeDemoPosts();
    await load();
    return removed;
  }

  List<Place> _places = [];
  List<Place> get places => _places;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// Avviso da mostrare sopra il feed; null se tutto funziona.
  String? _notice;
  String? get notice => _notice;

  /// Chiamato a ogni cambio di sessione; cambiando modalità si riparte.
  void setSession(UserAccount? user, JsonBinService database) {
    final modeChanged =
        user?.isDemo != _user?.isDemo || !identical(database, _database);
    _user = user;
    _database = database;
    if (modeChanged) {
      _all = [];
      _users = {};
      _notice = null;
    }
    // Seguiti cambiati: l'ordine del feed va ricalcolato. Si avvisa dopo,
    // perché questo metodo viene chiamato mentre si costruisce l'albero.
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    final database = _database;
    if (_isLoading || database == null) return;
    _isLoading = true;
    notifyListeners();
    _places = await seed.loadPlaces();
    var stored = const <Post>[];
    try {
      stored = await database.fetchPosts();
      _notice = database.isShowingCachedData
          ? 'Sei offline: stai vedendo l’ultima copia salvata.'
          : null;
    } on JsonBinException catch (error) {
      _notice = error.message;
    }
    _all = [...stored]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    try {
      _users = {for (final user in await database.fetchUsers()) user.id: user};
    } on JsonBinException {
      // Senza profili restano i post: cambia solo l'ordine.
    }
    _isLoading = false;
    notifyListeners();
  }

  Post? postById(String id) => _all.where((post) => post.id == id).firstOrNull;

  Iterable<Post> postsOfPlace(String placeId) =>
      posts.where((post) => post.placeId == placeId);

  /// Pubblica un post o salva una bozza; se esiste già (bozza modificata o
  /// pubblicata) lo sostituisce.
  Future<void> publish(Post post) async {
    await _database!.addPost(post);
    _all = [post, ..._all.where((item) => item.id != post.id)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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
    () => _database!.setRating(post.id, user.id, value),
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
      () => _database!.addComment(post.id, comment),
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
