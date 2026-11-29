import '../core/utils/json_utils.dart';
import 'interest.dart';

enum AuthProvider { google, demo }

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
    this.friends = const {},
  });

  /// Email Google: resta sul telefono e va nel database solo se l'utente
  /// sceglie di mostrarla nel profilo ([showEmail]).
  final String? email;
  final bool showEmail;

  /// Utenti seguiti come amici: i loro post compaiono per primi nel feed.
  final Set<String> friends;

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
    friends: readStringList(json, 'friends').toSet(),
    visits: {
      for (final entry in readMap(json, 'visits').entries)
        if (entry.value is String && DateTime.tryParse(entry.value) != null)
          entry.key: DateTime.parse(entry.value as String).toLocal(),
    },
  );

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
    'friends': friends.toList(),
    'visits': {
      for (final entry in visits.entries) entry.key: writeDate(entry.value),
    },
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
    Set<String>? friends,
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
    friends: friends ?? this.friends,
  );
}
