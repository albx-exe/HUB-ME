import 'package:material_ui/material_ui.dart';

/// Comuni e località della provincia mostrati nei filtri. Tindari è una
/// frazione di Patti, inclusa perché meta molto cercata.
const provinceAreas = [
  'Messina',
  'Taormina',
  'Milazzo',
  'Tindari',
  'Patti',
  'Lipari',
  'Barcellona Pozzo di Gotto',
  'Capo d\'Orlando',
  'Sant\'Agata di Militello',
  'Giardini Naxos',
  'Letojanni',
  'Castelmola',
  'Savoca',
  'Forza d\'Agrò',
  'Santo Stefano di Camastra',
  'Mistretta',
  'Montalbano Elicona',
  'Novara di Sicilia',
  'Castroreale',
  'San Marco d\'Alunzio',
  'Tortorici',
  'Floresta',
  'Francavilla di Sicilia',
  'Motta Camastra',
  'Gioiosa Marea',
  'Oliveri',
  'Rometta',
  'Scaletta Zanclea',
  'Santa Marina Salina',
];

/// Vero se un luogo o evento appartiene all'area scelta (comune, oppure
/// località citata nel nome, come Tindari).
bool inArea(String area, {required String municipality, String text = ''}) =>
    municipality == area || text.toLowerCase().contains(area.toLowerCase());

/// Etichetta e icona di ogni categoria di luogo.
const placeCategories = <String, (String, IconData)>{
  'monumento': ('Monumenti', Icons.account_balance),
  'chiesa': ('Chiese', Icons.church),
  'castello': ('Castelli', Icons.castle),
  'museo': ('Musei', Icons.museum),
  'borgo': ('Borghi', Icons.holiday_village),
  'spiaggia': ('Spiagge', Icons.beach_access),
  'isola': ('Isole', Icons.sailing),
  'natura': ('Natura', Icons.park),
  'piazza': ('Piazze', Icons.location_city),
  'ristorante': ('Cibo e bar', Icons.restaurant),
  'negozio': ('Negozi', Icons.storefront),
  'altro': ('Altro', Icons.place),
};

IconData categoryIcon(String category) =>
    (placeCategories[category] ?? placeCategories['altro']!).$2;
