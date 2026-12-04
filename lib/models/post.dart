import 'package:latlong2/latlong.dart';

import '../core/utils/json_utils.dart';
import 'user_account.dart';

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

enum MediaType { image, video }

/// Una foto o un video del post.
class PostMedia {
  const PostMedia(this.ref, [this.type = MediaType.image]);

  final String ref;
  final MediaType type;

  bool get isVideo => type == MediaType.video;

  factory PostMedia.fromJson(JsonMap json) => PostMedia(
    readString(json, 'ref'),
    MediaType.values.asNameMap()[json['type']] ?? MediaType.image,
  );

  JsonMap toJson() => {'ref': ref, 'type': type.name};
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
    this.mediaType = MediaType.image,
    this.imageCredit,
    this.authorPhotoUrl,
    this.placeId,
    this.placeName,
    this.position,
    this.hashtags = const [],
    this.ratings = const {},
    this.comments = const [],
    this.isPrivate = false,
    this.extraMedia = const [],
    this.authorType,
    this.isDraft = false,
    this.localFavorite = false,
  });

  /// Bozza: la vede solo l'autore, nella schermata "Le mie bozze".
  final bool isDraft;

  /// Categoria "Preferiti dei Messinesi": il consiglio di un messinese su un
  /// posto del catalogo. Conta di più nella sezione della Home.
  final bool localFavorite;

  /// Falso per i post di solo testo (senza foto né video).
  bool get hasMedia => imageRef.isNotEmpty;

  /// Messinese o turista al momento della pubblicazione: serve per "I
  /// preferiti dai Messinesi". Null nei post più vecchi.
  final UserType? authorType;

  /// Massimo di foto e video per post.
  static const maxMedia = 10;

  /// Foto e video oltre al primo, mostrati scorrendo.
  final List<PostMedia> extraMedia;

  List<PostMedia> get allMedia => [
    if (imageRef.isNotEmpty) PostMedia(imageRef, mediaType),
    ...extraMedia,
  ];

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;

  /// URL https, asset, "cartolina" oppure, in Demo, file sul telefono.
  final String imageRef;
  final MediaType mediaType;

  /// Autore e licenza della foto, da mostrare.
  final String? imageCredit;
  final String description;
  final DateTime createdAt;

  final String? placeId;
  final String? placeName;
  final LatLng? position;

  /// Senza il simbolo "#".
  final List<String> hashtags;

  /// Gradimento da 1 a 5 per ogni utente: uno solo a testa.
  final Map<String, int> ratings;
  final List<Comment> comments;

  /// "Visibile solo agli amici": nell'app lo vedono l'autore e chi ha con
  /// lui un follow reciproco. Il nome del campo resta per compatibilità con
  /// i post già salvati. Non è cifrato nel database.
  final bool isPrivate;

  /// L'icona del globo è attiva solo se il post ha una posizione.
  bool get canNavigate => position != null;

  bool get isVideo => mediaType == MediaType.video;

  /// Media da 1 a 5; null se nessuno ha votato.
  double? get averageRating => ratings.isEmpty
      ? null
      : ratings.values.fold<int>(0, (sum, value) => sum + value) /
            ratings.length;

  Post withRating(String userId, int? value) => copyWith(
    ratings: value == null
        ? ({...ratings}..remove(userId))
        : {...ratings, userId: value.clamp(1, 5)},
  );

  factory Post.fromJson(JsonMap json) {
    final ratings = <String, int>{
      // I vecchi "mi piace" valgono 5.
      for (final id in readStringList(json, 'likedBy')) id: 5,
      for (final entry in readMap(json, 'ratings').entries)
        if (entry.value is num)
          entry.key: (entry.value as num).round().clamp(1, 5),
    };
    return Post(
      id: readString(json, 'id'),
      authorId: readString(json, 'authorId'),
      authorName: readString(json, 'authorName', 'Utente'),
      authorPhotoUrl: readNullableString(json, 'authorPhotoUrl'),
      imageRef: readString(json, 'imageRef'),
      mediaType:
          MediaType.values.asNameMap()[json['mediaType']] ?? MediaType.image,
      imageCredit: readNullableString(json, 'imageCredit'),
      description: readString(json, 'description'),
      createdAt: readDate(json, 'createdAt'),
      placeId: readNullableString(json, 'placeId'),
      placeName: readNullableString(json, 'placeName'),
      position: readLatLng(json, 'position'),
      hashtags: readStringList(json, 'hashtags'),
      ratings: ratings,
      comments: readList(json, 'comments', Comment.fromJson),
      isPrivate: readBool(json, 'isPrivate'),
      extraMedia: readList(
        json,
        'extraMedia',
        PostMedia.fromJson,
      ).where((item) => item.ref.isNotEmpty).take(maxMedia - 1).toList(),
      authorType: UserType.values.asNameMap()[json['authorType']],
      isDraft: readBool(json, 'isDraft'),
      localFavorite: readBool(json, 'localFavorite'),
    );
  }

  JsonMap toJson() {
    final point = position;
    return {
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      'authorPhotoUrl': authorPhotoUrl,
      'imageRef': imageRef,
      'mediaType': mediaType.name,
      'imageCredit': imageCredit,
      'description': description,
      'createdAt': writeDate(createdAt),
      'placeId': placeId,
      'placeName': placeName,
      'position': point == null ? null : writeLatLng(point),
      'hashtags': hashtags,
      'ratings': ratings,
      'comments': comments.map((comment) => comment.toJson()).toList(),
      'isPrivate': isPrivate,
      'extraMedia': extraMedia.map((item) => item.toJson()).toList(),
      'authorType': authorType?.name,
      'isDraft': isDraft,
      'localFavorite': localFavorite,
    };
  }

  Post copyWith({
    Map<String, int>? ratings,
    List<Comment>? comments,
    bool? isDraft,
    DateTime? createdAt,
  }) => Post(
    id: id,
    authorId: authorId,
    authorName: authorName,
    authorPhotoUrl: authorPhotoUrl,
    imageRef: imageRef,
    mediaType: mediaType,
    imageCredit: imageCredit,
    description: description,
    createdAt: createdAt ?? this.createdAt,
    placeId: placeId,
    placeName: placeName,
    position: position,
    hashtags: hashtags,
    ratings: ratings ?? this.ratings,
    comments: comments ?? this.comments,
    isPrivate: isPrivate,
    extraMedia: extraMedia,
    authorType: authorType,
    isDraft: isDraft ?? this.isDraft,
    localFavorite: localFavorite,
  );
}
