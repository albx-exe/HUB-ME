import 'package:latlong2/latlong.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';
import 'interest.dart';

/// Recensione di un'edizione passata di un evento.
class EventReview {
  const EventReview({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.rating,
    required this.text,
    required this.createdAt,
    this.isVerifiedParticipant = false,
  });

  final String id;
  final String authorId;
  final String authorName;

  /// Da 1 a 5.
  final int rating;
  final String text;
  final DateTime createdAt;

  /// Predisposto per il futuro badge "Partecipante verificato". In produzione
  /// lo assegnerà il server (es. QR all'ingresso), mai l'app.
  final bool isVerifiedParticipant;

  factory EventReview.fromJson(JsonMap json) => EventReview(
        id: readString(json, 'id'),
        authorId: readString(json, 'authorId'),
        authorName: readString(json, 'authorName', 'Utente'),
        rating: readInt(json, 'rating', 1).clamp(1, 5),
        text: readString(json, 'text'),
        createdAt: readDate(json, 'createdAt'),
        isVerifiedParticipant: readBool(json, 'isVerifiedParticipant'),
      );

  JsonMap toJson() => {
        'id': id,
        'authorId': authorId,
        'authorName': authorName,
        'rating': rating,
        'text': text,
        'createdAt': writeDate(createdAt),
        'isVerifiedParticipant': isVerifiedParticipant,
      };
}

/// Evento in un comune della provincia di Messina.
class Event {
  const Event({
    required this.id,
    required this.title,
    required this.description,
    required this.municipality,
    required this.venue,
    required this.position,
    required this.startDate,
    required this.endDate,
    this.seriesId,
    this.imageRef,
    this.registrationUrl,
    this.interests = const {},
    this.reviews = const [],
    this.isDemo = false,
  });

  final String id;
  final String title;
  final String description;
  final String municipality;
  final String venue;
  final LatLng position;
  final DateTime startDate;
  final DateTime endDate;

  /// Collega le diverse edizioni dello stesso evento.
  final String? seriesId;
  final String? imageRef;
  final String? registrationUrl;
  final Set<Interest> interests;
  final List<EventReview> reviews;

  /// Evento inventato per la dimostrazione: la scheda deve dichiararlo.
  final bool isDemo;

  /// Decide la scheda: "Passati" oppure "In programma" (anche in corso).
  bool isPastAt(DateTime now) => endDate.isBefore(now);

  /// Media delle recensioni; null se non ce ne sono.
  double? get averageRating => reviews.isEmpty
      ? null
      : reviews.fold<int>(0, (sum, review) => sum + review.rating) /
          reviews.length;

  factory Event.fromJson(JsonMap json) {
    final start = readDate(json, 'startDate');
    return Event(
      id: readString(json, 'id'),
      title: readString(json, 'title'),
      description: readString(json, 'description'),
      municipality: readString(json, 'municipality', 'Messina'),
      venue: readString(json, 'venue'),
      position: readLatLng(json, 'position') ?? AppConstants.messinaCenter,
      startDate: start,
      endDate: readNullableDate(json, 'endDate') ?? start,
      seriesId: readNullableString(json, 'seriesId'),
      imageRef: readNullableString(json, 'imageRef'),
      registrationUrl: readNullableString(json, 'registrationUrl'),
      interests: Interest.listFromJson(json, 'interests'),
      reviews: readList(json, 'reviews', EventReview.fromJson),
      isDemo: readBool(json, 'isDemo'),
    );
  }

  JsonMap toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'municipality': municipality,
        'venue': venue,
        'position': writeLatLng(position),
        'startDate': writeDate(startDate),
        'endDate': writeDate(endDate),
        'seriesId': seriesId,
        'imageRef': imageRef,
        'registrationUrl': registrationUrl,
        'interests': Interest.listToJson(interests),
        'reviews': reviews.map((review) => review.toJson()).toList(),
        'isDemo': isDemo,
      };
}
