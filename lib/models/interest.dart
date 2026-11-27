import '../core/utils/json_utils.dart';

/// Gruppi in cui è diviso il catalogo degli interessi.
enum InterestCategory {
  cultura('Arte e cultura'),
  tecnologia('Tecnologia e scienza'),
  artigianato('Artigianato e fai da te'),
  gusto('Cibo e gusto'),
  natura('Natura e mare'),
  sport('Sport e benessere'),
  svago('Musica, svago e giochi'),
  societa('Società e stile di vita'),
  spiritualita('Religioni e spiritualità'),
  personali('Aggiunti da te');

  const InterestCategory(this.label);
  final String label;
}

/// Interesse dell'utente, oppure argomento di un luogo o di un evento.
///
/// Oltre al catalogo l'utente può crearne di personali. Nel database si salva
/// [name] (es. "gastronomia"), non l'etichetta.
class Interest {
  const Interest._(this.name, this.label, this.category, [this.parent]);

  /// Interesse scritto dall'utente; null se il testo è vuoto.
  static Interest? custom(String text) {
    final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return null;
    final short = String.fromCharCodes(clean.runes.take(30));
    // Se esiste già nel catalogo si usa quello.
    for (final item in values) {
      if (item.label.toLowerCase() == short.toLowerCase()) return item;
    }
    return Interest._(
      '$_customPrefix${short.toLowerCase()}',
      short,
      InterestCategory.personali,
    );
  }

  static const _customPrefix = 'custom:';

  final String name;
  final String label;
  final InterestCategory category;

  /// Argomento più ampio: chi sceglie "Elettronica" riceve anche consigli di
  /// "Informatica".
  final String? parent;

  bool get isCustom => category == InterestCategory.personali;

  /// Religione e testi liberi possono rivelare convinzioni personali (GDPR,
  /// art. 9): restano sul telefono e non vanno mai nel database.
  bool get isPrivate => isCustom || category == InterestCategory.spiritualita;

  // Argomenti usati da luoghi ed eventi.
  static const gastronomia = Interest._(
    'gastronomia',
    'Gastronomia',
    InterestCategory.gusto,
  );
  static const cultura = Interest._(
    'cultura',
    'Cultura',
    InterestCategory.cultura,
  );
  static const mare = Interest._('mare', 'Mare', InterestCategory.natura);
  static const informatica = Interest._(
    'informatica',
    'Informatica',
    InterestCategory.tecnologia,
  );
  static const luoghiDiCulto = Interest._(
    'luoghiDiCulto',
    'Luoghi di culto',
    InterestCategory.cultura,
  );
  static const movida = Interest._('movida', 'Movida', InterestCategory.svago);
  static const natura = Interest._('natura', 'Natura', InterestCategory.natura);
  static const sport = Interest._('sport', 'Sport', InterestCategory.sport);
  static const musica = Interest._('musica', 'Musica', InterestCategory.svago);

  static const values = [
    cultura,
    luoghiDiCulto,
    Interest._('arte', 'Arte', InterestCategory.cultura, 'cultura'),
    Interest._('pittura', 'Pittura', InterestCategory.cultura, 'cultura'),
    Interest._('scultura', 'Scultura', InterestCategory.cultura, 'cultura'),
    Interest._(
      'architettura',
      'Architettura',
      InterestCategory.cultura,
      'cultura',
    ),
    Interest._('storia', 'Storia', InterestCategory.cultura, 'cultura'),
    Interest._(
      'archeologia',
      'Archeologia',
      InterestCategory.cultura,
      'cultura',
    ),
    Interest._('musei', 'Musei', InterestCategory.cultura, 'cultura'),
    Interest._('teatro', 'Teatro', InterestCategory.cultura, 'cultura'),
    Interest._('cinema', 'Cinema', InterestCategory.cultura, 'cultura'),
    Interest._('fotografia', 'Fotografia', InterestCategory.cultura, 'cultura'),
    Interest._(
      'letteratura',
      'Letteratura',
      InterestCategory.cultura,
      'cultura',
    ),
    Interest._('poesia', 'Poesia', InterestCategory.cultura, 'cultura'),
    Interest._('lingue', 'Lingue', InterestCategory.cultura, 'cultura'),
    Interest._('filosofia', 'Filosofia', InterestCategory.cultura, 'cultura'),
    Interest._(
      'tradizioni',
      'Tradizioni locali',
      InterestCategory.cultura,
      'cultura',
    ),
    informatica,
    Interest._(
      'elettronica',
      'Elettronica',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._(
      'robotica',
      'Robotica',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._(
      'ai',
      'Intelligenza artificiale',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._(
      'cybersecurity',
      'Cybersecurity',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._(
      'programmazione',
      'Programmazione',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._(
      'stampa3d',
      'Stampa 3D',
      InterestCategory.tecnologia,
      'informatica',
    ),
    Interest._('astronomia', 'Astronomia', InterestCategory.tecnologia),
    Interest._('fisica', 'Fisica', InterestCategory.tecnologia),
    Interest._('matematica', 'Matematica', InterestCategory.tecnologia),
    Interest._('chimica', 'Chimica', InterestCategory.tecnologia),
    Interest._('biologia', 'Biologia', InterestCategory.tecnologia, 'natura'),
    Interest._('meccanica', 'Meccanica', InterestCategory.tecnologia),
    Interest._('droni', 'Droni', InterestCategory.tecnologia, 'informatica'),
    Interest._(
      'artigianato',
      'Artigianato',
      InterestCategory.artigianato,
      'cultura',
    ),
    Interest._('falegnameria', 'Falegnameria', InterestCategory.artigianato),
    Interest._('ceramica', 'Ceramica', InterestCategory.artigianato, 'cultura'),
    Interest._('sartoria', 'Sartoria e cucito', InterestCategory.artigianato),
    Interest._('gioielli', 'Gioielli', InterestCategory.artigianato),
    Interest._('restauro', 'Restauro', InterestCategory.artigianato, 'cultura'),
    Interest._('modellismo', 'Modellismo', InterestCategory.artigianato),
    Interest._('faidate', 'Fai da te', InterestCategory.artigianato),
    Interest._(
      'giardinaggio',
      'Giardinaggio',
      InterestCategory.artigianato,
      'natura',
    ),
    gastronomia,
    Interest._('cucina', 'Cucina', InterestCategory.gusto, 'gastronomia'),
    Interest._(
      'streetfood',
      'Street food',
      InterestCategory.gusto,
      'gastronomia',
    ),
    Interest._(
      'pasticceria',
      'Pasticceria e granite',
      InterestCategory.gusto,
      'gastronomia',
    ),
    Interest._('vino', 'Vino', InterestCategory.gusto, 'gastronomia'),
    Interest._(
      'birra',
      'Birra artigianale',
      InterestCategory.gusto,
      'gastronomia',
    ),
    Interest._('caffe', 'Caffè', InterestCategory.gusto, 'gastronomia'),
    Interest._(
      'vegano',
      'Cucina vegetariana',
      InterestCategory.gusto,
      'gastronomia',
    ),
    mare,
    natura,
    Interest._('spiagge', 'Spiagge', InterestCategory.natura, 'mare'),
    Interest._('subacquea', 'Immersioni', InterestCategory.natura, 'mare'),
    Interest._('pesca', 'Pesca', InterestCategory.natura, 'mare'),
    Interest._('vela', 'Vela e barche', InterestCategory.natura, 'mare'),
    Interest._('trekking', 'Trekking', InterestCategory.natura, 'natura'),
    Interest._(
      'montagna',
      'Montagna e vulcani',
      InterestCategory.natura,
      'natura',
    ),
    Interest._('animali', 'Animali', InterestCategory.natura, 'natura'),
    Interest._(
      'birdwatching',
      'Birdwatching',
      InterestCategory.natura,
      'natura',
    ),
    Interest._('ambiente', 'Ambiente', InterestCategory.natura, 'natura'),
    sport,
    Interest._('calcio', 'Calcio', InterestCategory.sport, 'sport'),
    Interest._('basket', 'Basket', InterestCategory.sport, 'sport'),
    Interest._('pallavolo', 'Pallavolo', InterestCategory.sport, 'sport'),
    Interest._('tennis', 'Tennis e padel', InterestCategory.sport, 'sport'),
    Interest._('nuoto', 'Nuoto', InterestCategory.sport, 'sport'),
    Interest._('corsa', 'Corsa', InterestCategory.sport, 'sport'),
    Interest._('ciclismo', 'Ciclismo', InterestCategory.sport, 'sport'),
    Interest._(
      'artiMarziali',
      'Arti marziali',
      InterestCategory.sport,
      'sport',
    ),
    Interest._('yoga', 'Yoga e benessere', InterestCategory.sport, 'sport'),
    Interest._('motori', 'Auto e moto', InterestCategory.sport),
    musica,
    movida,
    Interest._('concerti', 'Concerti', InterestCategory.svago, 'musica'),
    Interest._(
      'strumenti',
      'Strumenti musicali',
      InterestCategory.svago,
      'musica',
    ),
    Interest._('danza', 'Danza', InterestCategory.svago, 'musica'),
    Interest._('discoteche', 'Discoteche', InterestCategory.svago, 'movida'),
    Interest._(
      'videogiochi',
      'Videogiochi',
      InterestCategory.svago,
      'informatica',
    ),
    Interest._('giochiTavolo', 'Giochi da tavolo', InterestCategory.svago),
    Interest._('scacchi', 'Scacchi', InterestCategory.svago),
    Interest._('fumetti', 'Fumetti e anime', InterestCategory.svago, 'cultura'),
    Interest._('cosplay', 'Cosplay', InterestCategory.svago),
    Interest._('viaggi', 'Viaggi', InterestCategory.societa, 'cultura'),
    Interest._('moda', 'Moda', InterestCategory.societa),
    Interest._('shopping', 'Shopping', InterestCategory.societa, 'movida'),
    Interest._('design', 'Design', InterestCategory.societa, 'cultura'),
    Interest._('volontariato', 'Volontariato', InterestCategory.societa),
    Interest._('imprenditoria', 'Startup e impresa', InterestCategory.societa),
    Interest._('famiglia', 'Attività per famiglie', InterestCategory.societa),
    Interest._(
      'studio',
      'Studio e università',
      InterestCategory.societa,
      'cultura',
    ),
    Interest._(
      'cristianesimo',
      'Cristianesimo',
      InterestCategory.spiritualita,
      'luoghiDiCulto',
    ),
    Interest._('islam', 'Islam', InterestCategory.spiritualita),
    Interest._('ebraismo', 'Ebraismo', InterestCategory.spiritualita),
    Interest._('buddhismo', 'Buddhismo', InterestCategory.spiritualita),
    Interest._('induismo', 'Induismo', InterestCategory.spiritualita),
    Interest._(
      'altreReligioni',
      'Altre religioni',
      InterestCategory.spiritualita,
    ),
    Interest._('meditazione', 'Meditazione', InterestCategory.spiritualita),
    Interest._(
      'pellegrinaggi',
      'Pellegrinaggi',
      InterestCategory.spiritualita,
      'luoghiDiCulto',
    ),
  ];

  static final Map<String, Interest> _byName = {
    for (final item in values) item.name: item,
  };

  /// Converte la lista salvata, ignorando i valori sconosciuti.
  static Set<Interest> listFromJson(JsonMap json, String key) => {
    for (final name in readStringList(json, key))
      if (_byName[name] case final known?)
        known
      else if (name.startsWith(_customPrefix))
        ?custom(name.substring(_customPrefix.length)),
  };

  static List<String> listToJson(Iterable<Interest> interests) => [
    for (final interest in interests)
      // L'etichetta conserva maiuscole e accenti scelti dall'utente.
      interest.isCustom ? '$_customPrefix${interest.label}' : interest.name,
  ];

  /// Interessi dell'utente pertinenti a un luogo o evento: uguali, più
  /// specifici, oppure personali e citati nel [text].
  static Set<Interest> matching({
    required Set<Interest> user,
    required Set<Interest> topics,
    String text = '',
  }) {
    final names = {for (final topic in topics) topic.name};
    final lower = text.toLowerCase();
    return {
      for (final interest in user)
        if (names.contains(interest.name) ||
            names.contains(interest.parent) ||
            (interest.isCustom &&
                interest.label.length >= 3 &&
                lower.contains(interest.label.toLowerCase())))
          interest,
    };
  }

  @override
  bool operator ==(Object other) => other is Interest && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => label;
}
