import 'package:latlong2/latlong.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';
import 'audio_guide.dart';
import 'interest.dart';

/// Consiglio dei messinesi incluso nei dati dell'app: riempie la sezione
/// "I preferiti dai Messinesi" finché la community non ha abbastanza voti.
class LocalPick {
  const LocalPick({required this.score, required this.tip});

  /// Da 1 a 10: quanto il posto è amato da chi vive a Messina.
  final int score;

  /// Il consiglio, scritto come lo darebbe un messinese.
  final String tip;

  static LocalPick? fromJson(Object? json) {
    if (json is! JsonMap) return null;
    final tip = readString(json, 'tip');
    final score = json['score'];
    if (tip.isEmpty || score is! num) return null;
    return LocalPick(score: score.round().clamp(1, 10), tip: tip);
  }

  JsonMap toJson() => {'score': score, 'tip': tip};
}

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
    this.category = 'altro',
    this.addedBy,
    this.audioGuide,
    this.localPick,
  });

  /// Tipo di luogo: monumento, chiesa, spiaggia, negozio, ristorante…
  final String category;

  /// Utente che l'ha aggiunto; null per i luoghi del catalogo.
  final String? addedBy;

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

  /// Testi dell'audioguida scritti per questo luogo; null se mancano.
  final AudioGuide? audioGuide;

  /// Consiglio dei messinesi incluso nell'app; null se non c'è.
  final LocalPick? localPick;

  /// Es. "Piazza Cairoli, Messina".
  String get fullName => '$name, $municipality';

  /// Audioguida completa: quella scritta per il luogo oppure, per i posti
  /// aggiunti dagli utenti, una composta da panoramica, tipo e comune.
  AudioGuide get guide {
    final written = audioGuide;
    if (written != null && !written.isEmpty) return written;
    return AudioGuide([
      GuideSection(
        GuideSectionKind.history,
        'Benvenuto a $name, a $municipality. '
        '${overview.isEmpty ? '' : overview} '
        'È uno dei luoghi che raccontano la provincia di Messina, terra '
        'affacciata su due mari e sullo Stretto.',
      ),
      GuideSection(GuideSectionKind.details, _detailsHint),
      const GuideSection(
        GuideSectionKind.legends,
        'Da queste parti ogni luogo ha la sua storia: chiedi a chi abita qui. '
        'Sullo Stretto si racconta di Colapesce, il ragazzo che si immerse '
        'per reggere una delle tre colonne che sostengono la Sicilia.',
      ),
      GuideSection(
        GuideSectionKind.tips,
        'Controlla gli orari prima di partire e, se puoi, vieni con la luce '
        'del mattino o del tramonto. Guarda nel feed cosa consigliano gli '
        'altri utenti su $name.',
      ),
    ]);
  }

  String get _detailsHint => switch (category) {
    'chiesa' =>
      'Osserva la facciata e il portale, poi entra con calma: cerca gli '
          'altari laterali, i mosaici o le statue e la luce che entra dalle '
          'finestre.',
    'castello' =>
      'Segui il percorso delle mura e cerca torri, feritoie e porte: '
          'raccontano secoli di assedi. Dall\'alto il panorama abbraccia il '
          'paese e la costa.',
    'spiaggia' =>
      'Guarda il colore dell\'acqua che cambia con il fondale e, nelle '
          'giornate limpide, il profilo delle coste vicine all\'orizzonte.',
    'isola' =>
      'Osserva le rocce vulcaniche, i colori della costa e i borghi '
          'bianchi affacciati sul porto.',
    'borgo' =>
      'Perditi tra vicoli, scalinate e piazzette: guarda portali in pietra, '
          'balconi e chiese, e affacciati dai belvedere.',
    'natura' =>
      'Ascolta i suoni del luogo, osserva piante e uccelli e segui i '
          'sentieri segnalati senza lasciare traccia del tuo passaggio.',
    'museo' =>
      'Scegli due o tre opere e guardale da vicino: dettagli, colori e '
          'materiali raccontano più di una visita di corsa.',
    _ =>
      'Guardati intorno con calma: architettura, panorama e vita di tutti i '
          'giorni raccontano il carattere del posto.',
  };

  /// Vero se il testo digitato (es. "Cairoli") corrisponde a questo luogo.
  bool matches(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return false;
    return [
      fullName,
      ...aliases,
    ].any((value) => value.toLowerCase().contains(text));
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
    category: readString(json, 'category', 'altro'),
    addedBy: readNullableString(json, 'addedBy'),
    audioGuide: AudioGuide.fromJson(json['audioGuide']),
    localPick: LocalPick.fromJson(json['localPick']),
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
    'category': category,
    'addedBy': addedBy,
    if (audioGuide case final guide?) 'audioGuide': guide.toJson(),
    if (localPick case final pick?) 'localPick': pick.toJson(),
  };
}
