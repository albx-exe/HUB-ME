import 'package:latlong2/latlong.dart';

import '../core/utils/json_utils.dart';

/// Commento a un post.
class Comment {
  const Comment({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String text;
  final DateTime createdAt;

  factory Comment.fromJson(JsonMap json) => Comment(
        id: readString(json, 'id'),
        authorId: readString(json, 'authorId'),
        authorName: readString(json, 'authorName', 'Utente'),
        text: readString(json, 'text'),
        createdAt: readDate(json, 'createdAt'),
      );

  JsonMap toJson() => {
        'id': id,
        'authorId': authorId,
        'authorName': authorName,
        'text': text,
        'createdAt': writeDate(createdAt),
      };
}

/// Post del feed. I dati del luogo e dell'autore sono copiati nel post, così
/// il feed si mostra con una sola lettura da JSONBin.
class Post {
  const Post({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.imageRef,
    required this.description,
    required this.createdAt,
    this.imageCredit,
    this.authorPhotoUrl,
    this.placeId,
    this.placeName,
    this.position,
    this.hashtags = const [],
    this.likedBy = const {},
    this.comments = const [],
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;

  /// URL https oppure percorso di un asset locale.
  final String imageRef;

  /// Autore e licenza della foto, da mostrare.
  final String? imageCredit;
  final String description;
  final DateTime createdAt;

  final String? placeId;
  final String? placeName;
  final LatLng? position;

  /// Senza il simbolo "#".
  final List<String> hashtags;

  /// ID degli utenti: un insieme impedisce i "mi piace" doppi.
  final Set<String> likedBy;
  final List<Comment> comments;

  /// L'icona del globo è attiva solo se il post ha una posizione.
  bool get canNavigate => position != null;

  factory Post.fromJson(JsonMap json) => Post(
        id: readString(json, 'id'),
        authorId: readString(json, 'authorId'),
        authorName: readString(json, 'authorName', 'Utente'),
        authorPhotoUrl: readNullableString(json, 'authorPhotoUrl'),
        imageRef: readString(json, 'imageRef'),
        imageCredit: readNullableString(json, 'imageCredit'),
        description: readString(json, 'description'),
        createdAt: readDate(json, 'createdAt'),
        placeId: readNullableString(json, 'placeId'),
        placeName: readNullableString(json, 'placeName'),
        position: readLatLng(json, 'position'),
        hashtags: readStringList(json, 'hashtags'),
        likedBy: readStringList(json, 'likedBy').toSet(),
        comments: readList(json, 'comments', Comment.fromJson),
      );

  JsonMap toJson() {
    final point = position;
    return {
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      'authorPhotoUrl': authorPhotoUrl,
      'imageRef': imageRef,
      'imageCredit': imageCredit,
      'description': description,
      'createdAt': writeDate(createdAt),
      'placeId': placeId,
      'placeName': placeName,
      'position': point == null ? null : writeLatLng(point),
      'hashtags': hashtags,
      'likedBy': likedBy.toList(),
      'comments': comments.map((comment) => comment.toJson()).toList(),
    };
  }

  Post copyWith({Set<String>? likedBy, List<Comment>? comments}) => Post(
        id: id,
        authorId: authorId,
        authorName: authorName,
        authorPhotoUrl: authorPhotoUrl,
        imageRef: imageRef,
        imageCredit: imageCredit,
        description: description,
        createdAt: createdAt,
        placeId: placeId,
        placeName: placeName,
        position: position,
        hashtags: hashtags,
        likedBy: likedBy ?? this.likedBy,
        comments: comments ?? this.comments,
      );
}
