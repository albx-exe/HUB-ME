import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Risultato della ricerca: un edificio o un'attività con coordinate precise.
class FoundPlace {
  const FoundPlace({
    required this.name,
    required this.address,
    required this.municipality,
    required this.position,
    required this.category,
  });

  final String name;
  final String address;
  final String municipality;
  final LatLng position;
  final String category;
}

/// Ricerca di negozi, locali, monumenti ed edifici su OpenStreetMap
/// (Nominatim): gratuita e senza chiave. Limitata alla provincia di Messina.
///
/// Le regole d'uso chiedono al massimo una richiesta al secondo e
/// un'app riconoscibile: si cerca solo quando l'utente conferma.
class PlaceSearchService {
  PlaceSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _province = '14.25,38.85,15.70,37.75';

  Future<List<FoundPlace>> search(String query) async {
    final text = query.trim();
    if (text.length < 3) return [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': text,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '10',
      'countrycodes': 'it',
      'viewbox': _province,
      'bounded': '1',
      'accept-language': 'it',
    });
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'User-Agent': 'HubME/1.0 (prototipo hackathon Messina in Tasca)',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! List) return [];
      return [
        for (final item in body.whereType<Map<String, dynamic>>())
          ?_parse(item),
      ];
    } catch (_) {
      return [];
    }
  }

  static FoundPlace? _parse(Map<String, dynamic> item) {
    final lat = double.tryParse('${item['lat']}');
    final lon = double.tryParse('${item['lon']}');
    if (lat == null || lon == null) return null;
    final address = item['address'] is Map<String, dynamic>
        ? item['address'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final name = (item['name'] as String?)?.trim();
    final road = address['road'] as String?;
    final number = address['house_number'] as String?;
    final municipality =
        (address['city'] ??
                address['town'] ??
                address['village'] ??
                address['municipality'] ??
                'Provincia di Messina')
            .toString();
    return FoundPlace(
      name: name != null && name.isNotEmpty
          ? name
          : [?road, ?number].join(' ').trim().isEmpty
          ? municipality
          : [?road, ?number].join(' '),
      address: [?road, ?number].join(' '),
      municipality: municipality,
      position: LatLng(lat, lon),
      category: categoryFromOsm('${item['category']}', '${item['type']}'),
    );
  }

  /// Converte le etichette di OpenStreetMap nelle categorie dell'app.
  static String categoryFromOsm(String group, String type) {
    if (type == 'place_of_worship') return 'chiesa';
    if (type == 'castle') return 'castello';
    if (type == 'museum') return 'museo';
    if (type == 'beach') return 'spiaggia';
    if ([
      'restaurant',
      'cafe',
      'bar',
      'pub',
      'fast_food',
      'ice_cream',
    ].contains(type)) {
      return 'ristorante';
    }
    if (group == 'shop') return 'negozio';
    if (group == 'historic' || type == 'monument' || type == 'memorial') {
      return 'monumento';
    }
    if (group == 'natural' || group == 'leisure') return 'natura';
    if (group == 'tourism') return 'monumento';
    if (group == 'place') return 'borgo';
    return 'altro';
  }
}
