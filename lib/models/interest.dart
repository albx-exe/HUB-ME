import '../core/utils/json_utils.dart';

/// Interessi scelti nell'onboarding; classificano anche luoghi ed eventi.
/// Nel database si salva `name` (es. "gastronomia"), non l'etichetta.
enum Interest {
  gastronomia('Gastronomia'),
  cultura('Cultura'),
  mare('Mare'),
  informatica('Informatica'),
  luoghiDiCulto('Luoghi di culto'),
  movida('Movida'),
  natura('Natura'),
  sport('Sport'),
  musica('Musica');

  const Interest(this.label);

  /// Testo mostrato all'utente.
  final String label;

  /// Converte la lista salvata, ignorando i valori sconosciuti.
  static Set<Interest> listFromJson(JsonMap json, String key) {
    final names = readStringList(json, key);
    return Interest.values.where((i) => names.contains(i.name)).toSet();
  }

  static List<String> listToJson(Set<Interest> interests) =>
      interests.map((interest) => interest.name).toList();
}
