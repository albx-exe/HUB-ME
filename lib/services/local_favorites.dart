import '../models/place.dart';
import '../models/post.dart';
import '../models/user_account.dart';

/// Un posto nella sezione "I preferiti dai Messinesi".
class LocalFavorite {
  const LocalFavorite({
    required this.place,
    required this.score,
    this.recommendations = 0,
    this.localRatings = 0,
    this.averageRating,
  });

  final Place place;
  final double score;

  /// Post pubblicati qui da utenti messinesi.
  final int recommendations;

  /// Voti dati dai messinesi ai post di questo posto.
  final int localRatings;

  /// Media dei voti dei messinesi; null se non ce ne sono.
  final double? averageRating;

  /// Vero se in classifica grazie ai dati della community e non solo al
  /// consiglio incluso nell'app.
  bool get fromCommunity => recommendations > 0 || localRatings > 0;
}

/// Classifica dei posti più amati da chi è registrato come messinese.
///
/// Contano solo i messinesi: i loro post su un posto (3 punti, 5 se nella
/// categoria "Preferiti dei Messinesi"), i voti che danno ai post di quel
/// posto (da -1 a +2) e i loro commenti (0,5). Ai punti della community si somma metà del punteggio del
/// consiglio incluso nell'app ([Place.localPick], da 1 a 10): con pochi dati
/// la sezione resta piena, e appena la community cresce sono i suoi voti a
/// decidere l'ordine.
List<LocalFavorite> rankLocalFavorites({
  required List<Place> places,
  required List<Post> posts,
  required Set<String> localUserIds,
  int limit = 8,
}) {
  bool isLocal(Post post) =>
      post.authorType == UserType.messinese ||
      localUserIds.contains(post.authorId);

  final byPlace = <String, List<Post>>{};
  for (final post in posts) {
    final placeId = post.placeId;
    if (placeId == null || post.isPrivate || post.isDraft) continue;
    byPlace.putIfAbsent(placeId, () => []).add(post);
  }

  final ranked = <LocalFavorite>[];
  for (final place in places) {
    final placePosts = byPlace[place.id] ?? const <Post>[];
    var score = 0.0;
    var recommendations = 0;
    final ratings = <int>[];
    for (final post in placePosts) {
      if (isLocal(post)) {
        recommendations++;
        // Un post nella categoria "Preferiti dei Messinesi" vale di più.
        score += post.localFavorite ? 5 : 3;
      }
      for (final MapEntry(key: userId, value: value) in post.ratings.entries) {
        if (!localUserIds.contains(userId)) continue;
        ratings.add(value);
        score += switch (value) {
          5 => 2,
          4 => 1.5,
          3 => 0.5,
          2 => 0,
          _ => -1,
        };
      }
      score +=
          post.comments
              .where((comment) => localUserIds.contains(comment.authorId))
              .length *
          0.5;
    }
    final pick = place.localPick;
    if (pick != null) score += pick.score / 2;
    if (score <= 0) continue;
    ranked.add(
      LocalFavorite(
        place: place,
        score: score,
        recommendations: recommendations,
        localRatings: ratings.length,
        averageRating: ratings.isEmpty
            ? null
            : ratings.reduce((a, b) => a + b) / ratings.length,
      ),
    );
  }
  ranked.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.place.name.compareTo(b.place.name);
  });
  return ranked.take(limit).toList();
}
