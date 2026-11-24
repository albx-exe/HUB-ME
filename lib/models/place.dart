import 'package:latlong2/latlong.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';
import 'interest.dart';

/// Scheda di un luogo ("Posto") di Messina o provincia.
///
/// La "Sintesi della Community" non è un campo: viene generata da Groq a
/// partire dai post con lo stesso [id] in `placeId`.
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.municipality,
    required this.overview,
    required this.position,
    this.address = '',
    this.imageRef,
    this.imageCredit,
    this.interests = const {},
    this.aliases = const [],
  });

  final String id;
  final String name;

  /// Comune della provincia (es. "Messina", "Taormina").
  final String municipality;

  /// Panoramica generale.
  final String overview;
  final LatLng position;
  final String address;

  /// URL https oppure percorso di un asset locale.
  final String? imageRef;

  /// Autore e licenza della foto, da mostrare.
  final String? imageCredit;
  final Set<Interest> interests;

  /// Nomi alternativi per l'autocompletamento.
  final List<String> aliases;

  /// Es. "Piazza Cairoli, Messina".
  String get fullName => '$name, $municipality';

  /// Vero se il testo digitato (es. "Cairoli") corrisponde a questo luogo.
  bool matches(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return false;
    return [fullName, ...aliases]
        .any((value) => value.toLowerCase().contains(text));
  }

  factory Place.fromJson(JsonMap json) => Place(
        id: readString(json, 'id'),
        name: readString(json, 'name'),
        municipality: readString(json, 'municipality', 'Messina'),
        overview: readString(json, 'overview'),
        position: readLatLng(json, 'position') ?? AppConstants.messinaCenter,
        address: readString(json, 'address'),
        imageRef: readNullableString(json, 'imageRef'),
        imageCredit: readNullableString(json, 'imageCredit'),
        interests: Interest.listFromJson(json, 'interests'),
        aliases: readStringList(json, 'aliases'),
      );

  JsonMap toJson() => {
        'id': id,
        'name': name,
        'municipality': municipality,
        'overview': overview,
        'position': writeLatLng(position),
        'address': address,
        'imageRef': imageRef,
        'imageCredit': imageCredit,
        'interests': Interest.listToJson(interests),
        'aliases': aliases,
      };
}
