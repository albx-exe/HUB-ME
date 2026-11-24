import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';

import '../core/config/api_config.dart';
import '../models/user_account.dart';

/// Errore di accesso con un messaggio adatto all'utente.
class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
}

/// Accesso con Google, oppure come ospite per le prove della giuria.
class AuthService {
  Future<void>? _initialization;

  bool get isGoogleAvailable => ApiConfig.isGoogleConfigured;

  Future<void> _initialize() =>
      _initialization ??= GoogleSignIn.instance.initialize(
        serverClientId: ApiConfig.googleServerClientId,
      );

  /// Restituisce null se l'utente chiude la finestra di Google.
  Future<UserAccount?> signInWithGoogle() async {
    if (!isGoogleAvailable) {
      throw const AuthException(
          'Accesso Google non configurato: usa la modalità Demo.');
    }
    try {
      await _initialize();
      final account = await GoogleSignIn.instance.authenticate();
      return UserAccount(
        // L'ID Google non viene salvato: se ne ricava uno diverso e stabile.
        id: const Uuid().v5(Namespace.url.value, 'hubme:google:${account.id}'),
        displayName: account.displayName ?? 'Utente Google',
        photoUrl: account.photoUrl,
        provider: AuthProvider.google,
        createdAt: DateTime.now(),
      );
    } on GoogleSignInException catch (error) {
      switch (error.code) {
        // Su Android può indicare anche una firma (SHA-1) non registrata.
        case GoogleSignInExceptionCode.canceled:
          return null;
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw const AuthException(
              'Configurazione Google non valida: usa la modalità Demo.');
        default:
          throw const AuthException(
              'Accesso Google non riuscito. Riprova o usa la modalità Demo.');
      }
    } on Exception {
      _initialization = null;
      throw const AuthException(
          'Google non è raggiungibile. Riprova o usa la modalità Demo.');
    }
  }

  UserAccount createGuest() => UserAccount(
        id: 'demo-${const Uuid().v4()}',
        displayName: 'Ospite',
        provider: AuthProvider.demo,
        createdAt: DateTime.now(),
      );

  Future<void> signOut(UserAccount user) async {
    if (user.isDemo || !isGoogleAvailable) return;
    try {
      await _initialize();
      await GoogleSignIn.instance.signOut();
    } on Exception {
      // L'uscita dall'app deve riuscire anche se Google non risponde.
    }
  }
}
