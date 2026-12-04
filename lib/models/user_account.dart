import '../core/utils/json_utils.dart';
import 'interest.dart';

enum AuthProvider { google, demo }

/// Chi è l'utente: scelto all'inizio, modificabile dal profilo.
enum UserType {
  messinese('Messinese', 'Conosco il territorio'),
  turista('Turista', 'Sto scoprendo Messina');

  const UserType(this.label, this.description);

  final String label;
  final String description;
}

/// Rapporto tra l'utente attuale e un altro.
enum Relation {
  /// Nessun legame.
  none,

  /// Lo segui tu, lui non ti segue.
  following,

  /// Ti segue, ma tu non lo segui.
  follower,

  /// Vi seguite a vicenda: siete amici.
  friend,
}

/// Account salvato su JSONBin.io.
///
/// L'email Google NON viene salvata: l'app non ne ha bisogno e il bin è
/// leggibile con la chiave inclusa nell'APK. La posizione non è mai salvata.
class UserAccount {
  const UserAccount({
    required this.id,
    required this.displayName,
    required this.provider,
    required this.createdAt,
    this.photoUrl,
    this.bio = '',
    this.interests = const {},
    this.onboardingCompleted = false,
    this.visits = const {},
    this.email,
    this.showEmail = false,
    this.following = const {},
    this.userType,
    this.placeCheckIns = const {},
    this.adventureVisits = const {},
    this.eventCheckIns = const {},
  });

  /// Ultimo check-in GPS in ogni posto: serve alle sfide, che contano solo
  /// le visite fatte mentre la sfida è in corso.
  final Map<String, DateTime> placeCheckIns;

  /// Posti del "Programma Avventura" raggiunti e verificati con il GPS
  /// (5 punti ciascuno, una volta per posto).
  final Map<String, DateTime> adventureVisits;

  /// Eventi a cui l'utente ha partecipato, verificati con il GPS mentre
  /// l'evento era in corso (10 punti ciascuno).
  final Map<String, DateTime> eventCheckIns;

  /// Email Google: resta sul telefono e va nel database solo se l'utente
  /// sceglie di mostrarla nel profilo ([showEmail]).
  final String? email;
  final bool showEmail;

  /// Utenti seguiti. Se anche loro seguono questo utente, sono "Amici".
  /// Nel database si chiama `following`; i profili salvati prima usavano
  /// `friends`, che viene ancora letto e scritto per compatibilità.
  final Set<String> following;

  /// Messinese o turista; null per i profili creati prima della scelta.
  final UserType? userType;

  bool get isLocal => userType == UserType.messinese;

  /// Posti visitati davvero (verificati con il GPS) e quando. Si salva solo
  /// l'identificativo del posto, mai la posizione.
  final Map<String, DateTime> visits;

  static const maxNameLength = 40;
  static const maxBioLength = 150;

  final String id;
  final String displayName;
  final AuthProvider provider;
  final DateTime createdAt;

  /// URL https (Google o Cloudinary) oppure, in Demo, file sul telefono.
  final String? photoUrl;

  /// Breve presentazione, visibile agli altri utenti.
  final String bio;
  final Set<Interest> interests;
  final bool onboardingCompleted;

  bool get isDemo => provider == AuthProvider.demo;

  factory UserAccount.fromJson(JsonMap json) => UserAccount(
    id: readString(json, 'id'),
    displayName: readString(json, 'displayName', 'Utente'),
    provider:
        AuthProvider.values.asNameMap()[json['provider']] ?? AuthProvider.demo,
    createdAt: readDate(json, 'createdAt'),
    photoUrl: readNullableString(json, 'photoUrl'),
    bio: readString(json, 'bio'),
    interests: Interest.listFromJson(json, 'interests'),
    onboardingCompleted: readBool(json, 'onboardingCompleted'),
    email: readNullableString(json, 'email'),
    showEmail: readBool(json, 'showEmail'),
    following: {
      ...readStringList(json, 'following'),
      ...readStringList(json, 'friends'),
    },
    userType: UserType.values.asNameMap()[json['userType']],
    visits: _readDates(json, 'visits'),
    placeCheckIns: _readDates(json, 'placeCheckIns'),
    adventureVisits: _readDates(json, 'adventureVisits'),
    eventCheckIns: _readDates(json, 'eventCheckIns'),
  );

  static Map<String, DateTime> _readDates(JsonMap json, String key) => {
    for (final entry in readMap(json, key).entries)
      if (entry.value is String && DateTime.tryParse(entry.value) != null)
        entry.key: DateTime.parse(entry.value as String).toLocal(),
  };

  static JsonMap _writeDates(Map<String, DateTime> dates) => {
    for (final entry in dates.entries) entry.key: writeDate(entry.value),
  };

  JsonMap toJson() => {
    'id': id,
    'displayName': displayName,
    'provider': provider.name,
    'createdAt': writeDate(createdAt),
    'photoUrl': photoUrl,
    'bio': bio,
    'interests': Interest.listToJson(interests),
    'onboardingCompleted': onboardingCompleted,
    'email': email,
    'showEmail': showEmail,
    'following': following.toList(),
    // Vecchio nome, per le versioni dell'app già installate.
    'friends': following.toList(),
    'userType': userType?.name,
    'visits': _writeDates(visits),
    'placeCheckIns': _writeDates(placeCheckIns),
    'adventureVisits': _writeDates(adventureVisits),
    'eventCheckIns': _writeDates(eventCheckIns),
  };

  /// Versione per il database: senza gli interessi privati.
  JsonMap toRemoteJson() => {
    ...toJson(),
    // L'email va nel database solo se l'utente sceglie di mostrarla.
    'email': showEmail ? email : null,
    'interests': Interest.listToJson(
      interests.where((item) => !item.isPrivate),
    ),
  };

  UserAccount copyWith({
    String? displayName,
    String? photoUrl,
    String? bio,
    Set<Interest>? interests,
    bool? onboardingCompleted,
    Map<String, DateTime>? visits,
    String? email,
    bool? showEmail,
    Set<String>? following,
    UserType? userType,
    Map<String, DateTime>? placeCheckIns,
    Map<String, DateTime>? adventureVisits,
    Map<String, DateTime>? eventCheckIns,
  }) => UserAccount(
    id: id,
    displayName: displayName ?? this.displayName,
    provider: provider,
    createdAt: createdAt,
    photoUrl: photoUrl ?? this.photoUrl,
    bio: bio ?? this.bio,
    interests: interests ?? this.interests,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    visits: visits ?? this.visits,
    email: email ?? this.email,
    showEmail: showEmail ?? this.showEmail,
    following: following ?? this.following,
    userType: userType ?? this.userType,
    placeCheckIns: placeCheckIns ?? this.placeCheckIns,
    adventureVisits: adventureVisits ?? this.adventureVisits,
    eventCheckIns: eventCheckIns ?? this.eventCheckIns,
  );
}
