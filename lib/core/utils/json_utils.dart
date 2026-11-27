import 'package:latlong2/latlong.dart';

/// Lettura tollerante del JSON: i bin si possono modificare a mano, quindi un
/// campo mancante o del tipo sbagliato non deve far chiudere l'app.
typedef JsonMap = Map<String, dynamic>;

String readString(JsonMap json, String key, [String fallback = '']) {
  final value = json[key];
  return value is String ? value : fallback;
}

String? readNullableString(JsonMap json, String key) {
  final value = json[key];
  return value is String && value.isNotEmpty ? value : null;
}

int readInt(JsonMap json, String key, [int fallback = 0]) {
  final value = json[key];
  return value is num && value.isFinite ? value.toInt() : fallback;
}

bool readBool(JsonMap json, String key, [bool fallback = false]) {
  final value = json[key];
  return value is bool ? value : fallback;
}

List<String> readStringList(JsonMap json, String key) {
  final value = json[key];
  return value is List ? value.whereType<String>().toList() : [];
}

/// Le date viaggiano in UTC (ISO 8601) e si mostrano nell'ora locale.
/// Se la data manca si usa il 1970, riconoscibile come valore non valido.
DateTime readDate(JsonMap json, String key) =>
    readNullableDate(json, key) ??
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true).toLocal();

DateTime? readNullableDate(JsonMap json, String key) {
  final value = json[key];
  return value is String ? DateTime.tryParse(value)?.toLocal() : null;
}

String writeDate(DateTime date) => date.toUtc().toIso8601String();

/// Legge una lista di oggetti, scartando gli elementi non validi.
List<T> readList<T>(JsonMap json, String key, T Function(JsonMap) fromJson) {
  final value = json[key];
  if (value is! List) return [];
  return [
    for (final item in value)
      if (item is Map<String, dynamic>) fromJson(item),
  ];
}

/// Coordinate nel formato {"lat": .., "lng": ..}; null se assenti o fuori
/// intervallo.
LatLng? readLatLng(JsonMap json, String key) {
  final value = json[key];
  return value is Map<String, dynamic> ? parseLatLng(value) : null;
}

LatLng? parseLatLng(JsonMap map) {
  final lat = map['lat'];
  final lng = map['lng'];
  if (lat is! num || lng is! num) return null;
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
}

JsonMap writeLatLng(LatLng point) => {
  'lat': point.latitude,
  'lng': point.longitude,
};

double readDouble(JsonMap json, String key, [double fallback = 0]) {
  final value = json[key];
  return value is num && value.isFinite ? value.toDouble() : fallback;
}

/// Oggetto annidato; vuoto se assente o di tipo diverso.
JsonMap readMap(JsonMap json, String key) {
  final value = json[key];
  return value is Map<String, dynamic> ? value : {};
}
