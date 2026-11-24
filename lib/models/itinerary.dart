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
    this.isDone = false,
  });

  final StopType type;

  /// ID del luogo o dell'evento.
  final String refId;
  final String title;

  /// Vero se aggiunta dal pulsante "Consigli".
  final bool isSuggested;

  /// Spuntata dall'utente. Nei Ricordi, falso si mostra con una X.
  final bool isDone;

  factory ItineraryStop.fromJson(JsonMap json) => ItineraryStop(
        type: StopType.values.asNameMap()[json['type']] ?? StopType.place,
        refId: readString(json, 'refId'),
        title: readString(json, 'title'),
        isSuggested: readBool(json, 'isSuggested'),
        isDone: readBool(json, 'isDone'),
      );

  JsonMap toJson() => {
        'type': type.name,
        'refId': refId,
        'title': title,
        'isSuggested': isSuggested,
        'isDone': isDone,
      };

  ItineraryStop copyWith({required bool isDone}) => ItineraryStop(
        type: type,
        refId: refId,
        title: title,
        isSuggested: isSuggested,
        isDone: isDone,
      );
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
    this.completedAt,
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

  /// Quando l'avventura è stata conclusa; null se è ancora in programma.
  final DateTime? completedAt;

  /// Le avventure concluse stanno nei Ricordi.
  bool get isMemory => completedAt != null;

  int get doneCount => stops.where((stop) => stop.isDone).length;

  List<ItineraryStop> get undoneStops =>
      stops.where((stop) => !stop.isDone).toList();

  /// L'ultimo giorno è passato: si propone di conservarla nei Ricordi.
  bool isOverAt(DateTime now) => !now.isBefore(
      DateTime(endDate.year, endDate.month, endDate.day + 1));

  /// Momento del promemoria: 2 giorni di calendario prima, alle 10:00. Si usa
  /// il calendario e non "48 ore" per non sbagliare al cambio dell'ora.
  DateTime get reminderAt => DateTime(
        startDate.year,
        startDate.month,
        startDate.day - AppConstants.itineraryReminderAdvanceDays,
        AppConstants.itineraryReminderHour,
      );

  /// Nessun promemoria se il momento è passato o l'avventura è conclusa.
  bool canScheduleReminder(DateTime now) =>
      !isMemory && reminderAt.isAfter(now);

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
      completedAt: readNullableDate(json, 'completedAt'),
    );
  }

  JsonMap toJson() {
    final completed = completedAt;
    return {
      'id': id,
      'ownerId': ownerId,
      'title': title,
      'startDate': writeDate(startDate),
      'endDate': writeDate(endDate),
      'notificationId': notificationId,
      'stops': stops.map((stop) => stop.toJson()).toList(),
      'completedAt': completed == null ? null : writeDate(completed),
    };
  }

  Itinerary copyWith({
    List<ItineraryStop>? stops,
    DateTime? completedAt,
  }) =>
      Itinerary(
        id: id,
        ownerId: ownerId,
        title: title,
        startDate: startDate,
        endDate: endDate,
        notificationId: notificationId,
        stops: stops ?? this.stops,
        completedAt: completedAt ?? this.completedAt,
      );
}
