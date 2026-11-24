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
    this.interests = const {},
    this.onboardingCompleted = false,
  });

  final String id;
  final String displayName;
  final AuthProvider provider;
  final DateTime createdAt;
  final String? photoUrl;
  final Set<Interest> interests;
  final bool onboardingCompleted;

  bool get isDemo => provider == AuthProvider.demo;

  factory UserAccount.fromJson(JsonMap json) => UserAccount(
        id: readString(json, 'id'),
        displayName: readString(json, 'displayName', 'Utente'),
        provider: AuthProvider.values.asNameMap()[json['provider']] ??
            AuthProvider.demo,
        createdAt: readDate(json, 'createdAt'),
        photoUrl: readNullableString(json, 'photoUrl'),
        interests: Interest.listFromJson(json, 'interests'),
        onboardingCompleted: readBool(json, 'onboardingCompleted'),
      );

  JsonMap toJson() => {
        'id': id,
        'displayName': displayName,
        'provider': provider.name,
        'createdAt': writeDate(createdAt),
        'photoUrl': photoUrl,
        'interests': Interest.listToJson(interests),
        'onboardingCompleted': onboardingCompleted,
      };

  /// Versione per il database: senza gli interessi privati.
  JsonMap toRemoteJson() => {
        ...toJson(),
        'interests':
            Interest.listToJson(interests.where((item) => !item.isPrivate)),
      };

  UserAccount copyWith({
    Set<Interest>? interests,
    bool? onboardingCompleted,
  }) =>
      UserAccount(
        id: id,
        displayName: displayName,
        provider: provider,
        createdAt: createdAt,
        photoUrl: photoUrl,
        interests: interests ?? this.interests,
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      );
}
