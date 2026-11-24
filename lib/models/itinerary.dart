import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';

enum StopType { place, event }

/// Tappa: riferimento a un luogo o a un evento.
class ItineraryStop {
  const ItineraryStop({
    required this.type,
    required this.refId,
    required this.title,
    this.isSuggested = false,
  });

  final StopType type;

  /// ID del luogo o dell'evento.
  final String refId;
  final String title;

  /// Vero se aggiunta dal pulsante "Consigli".
  final bool isSuggested;

  factory ItineraryStop.fromJson(JsonMap json) => ItineraryStop(
        type: StopType.values.asNameMap()[json['type']] ?? StopType.place,
        refId: readString(json, 'refId'),
        title: readString(json, 'title'),
        isSuggested: readBool(json, 'isSuggested'),
      );

  JsonMap toJson() => {
        'type': type.name,
        'refId': refId,
        'title': title,
        'isSuggested': isSuggested,
      };
}

/// Itinerario del "Programma Avventura".
class Itinerary {
  const Itinerary({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.notificationId,
    this.stops = const [],
  });

  final String id;
  final String ownerId;
  final String title;
  final DateTime startDate;
  final DateTime endDate;

  /// ID intero (32 bit) con cui Android identifica il promemoria: serve per
  /// annullarlo quando l'itinerario cambia.
  final int notificationId;
  final List<ItineraryStop> stops;

  /// Momento del promemoria: 2 giorni di calendario prima, alle 10:00. Si usa
  /// il calendario e non "48 ore" per non sbagliare al cambio dell'ora.
  DateTime get reminderAt => DateTime(
        startDate.year,
        startDate.month,
        startDate.day - AppConstants.itineraryReminderAdvanceDays,
        AppConstants.itineraryReminderHour,
      );

  /// Se il momento è già passato non c'è nulla da programmare.
  bool canScheduleReminder(DateTime now) => reminderAt.isAfter(now);

  factory Itinerary.fromJson(JsonMap json) {
    final start = readDate(json, 'startDate');
    return Itinerary(
      id: readString(json, 'id'),
      ownerId: readString(json, 'ownerId'),
      title: readString(json, 'title'),
      startDate: start,
      endDate: readNullableDate(json, 'endDate') ?? start,
      notificationId: readInt(json, 'notificationId'),
      stops: readList(json, 'stops', ItineraryStop.fromJson),
    );
  }

  JsonMap toJson() => {
        'id': id,
        'ownerId': ownerId,
        'title': title,
        'startDate': writeDate(startDate),
        'endDate': writeDate(endDate),
        'notificationId': notificationId,
        'stops': stops.map((stop) => stop.toJson()).toList(),
      };

  Itinerary copyWith({
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    List<ItineraryStop>? stops,
  }) =>
      Itinerary(
        id: id,
        ownerId: ownerId,
        title: title ?? this.title,
        startDate: startDate ?? this.startDate,
        endDate: endDate ?? this.endDate,
        notificationId: notificationId,
        stops: stops ?? this.stops,
      );
}
