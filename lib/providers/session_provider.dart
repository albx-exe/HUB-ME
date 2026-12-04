import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/json_utils.dart';
import '../models/interest.dart';
import '../models/user_account.dart';
import '../services/auth_service.dart';
import '../services/jsonbin_service.dart';

/// Passi che portano alla schermata principale.
enum SessionStep { loading, login, privacy, onboarding, ready }

/// Sessione dell'utente: accesso, consensi e interessi.
///
/// I consensi sono due: l'informativa, necessaria per usare l'app, e i sensori,
/// facoltativi e revocabili. Prima dell'informativa non si invia nulla a
/// JSONBin e prima del secondo consenso non si attivano GPS e sensori.
class SessionProvider extends ChangeNotifier {
  SessionProvider({
    required this.auth,
    required this.database,
    JsonBinService? demoDatabase,
  }) : demoDatabase =
           demoDatabase ??
           JsonBinService(useEnvironment: false, namespace: 'demo');

  final AuthService auth;

  /// Database ufficiale (JSONBin, o il telefono se non configurato).
  final JsonBinService database;

  /// Dati della modalità Demo: solo sul telefono, mai mescolati ai veri.
  final JsonBinService demoDatabase;

  /// Database della modalità in uso.
  JsonBinService get store => _user?.isDemo ?? false ? demoDatabase : database;

  static const _userKey = 'session_user';
  static const _guestKey = 'session_guest';
  static const _pendingSyncKey = 'session_pending_sync';

  UserAccount? _user;
  UserAccount? get user => _user;

  bool _isLoading = true;
  bool _privacyAccepted = false;
  bool _sensorsAllowed = false;

  /// Da controllare prima di avviare GPS, bussola e giroscopio.
  bool get sensorsAllowed => _privacyAccepted && _sensorsAllowed;

  SessionStep get step {
    final user = _user;
    if (_isLoading) return SessionStep.loading;
    if (user == null) return SessionStep.login;
    if (!_privacyAccepted) return SessionStep.privacy;
    if (!user.onboardingCompleted) return SessionStep.onboarding;
    return SessionStep.ready;
  }

  /// Ripristina la sessione salvata sul telefono.
  Future<void> restore() async {
    final preferences = await SharedPreferences.getInstance();
    _user = _decode(preferences.getString(_userKey));
    await _loadConsents();
    _isLoading = false;
    notifyListeners();
    if (preferences.getBool(_pendingSyncKey) ?? false) await _sync();
  }

  /// Falso se l'utente ha annullato.
  Future<bool> signInWithGoogle() async {
    final account = await auth.signInWithGoogle();
    if (account == null) return false;
    await _open(account);
    return true;
  }

  /// Ospite locale: non più accessibile dall'app (la modalità Demo è stata
  /// tolta), resta solo per i test automatici.
  @visibleForTesting
  Future<void> signInAsGuest() async {
    final preferences = await SharedPreferences.getInstance();
    final guest =
        _decode(preferences.getString(_guestKey)) ?? auth.createGuest();
    await preferences.setString(_guestKey, jsonEncode(guest.toJson()));
    await _open(guest);
  }

  Future<void> _open(UserAccount account) async {
    _user = account;
    await _loadConsents();
    await _saveUserLocally();
    if (_privacyAccepted) await _loadRemoteProfile();
    notifyListeners();
  }

  Future<void> acceptPrivacy({required bool allowSensors}) async {
    final user = _user;
    if (user == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(
      _privacyKey(user),
      AppConstants.privacyPolicyVersion,
    );
    // Data del consenso: il GDPR chiede di poterlo dimostrare (art. 7).
    await preferences.setString(
      '${_privacyKey(user)}_date',
      writeDate(DateTime.now()),
    );
    await preferences.setBool(_sensorsKey(user), allowSensors);
    _privacyAccepted = true;
    _sensorsAllowed = allowSensors;
    await _loadRemoteProfile();
    notifyListeners();
  }

  Future<void> setSensorsAllowed(bool allowed) async {
    final user = _user;
    if (user == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_sensorsKey(user), allowed);
    _sensorsAllowed = allowed;
    notifyListeners();
  }

  /// Vero se gli interessi sono arrivati al database, falso se per ora sono
  /// solo sul telefono (si ritenta al prossimo avvio).
  Future<bool> saveInterests(Set<Interest> interests) async {
    final user = _user;
    if (user == null) return false;
    _user = user.copyWith(interests: interests, onboardingCompleted: true);
    await _saveUserLocally();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _privateKey(user),
      Interest.listToJson(interests.where((item) => item.isPrivate)),
    );
    final synced = await _sync();
    notifyListeners();
    return synced;
  }

  /// Nome, foto e presentazione del profilo.
  Future<bool> updateProfile({
    required String displayName,
    required String bio,
    String? photoUrl,
  }) async {
    final user = _user;
    if (user == null) return false;
    _user = user.copyWith(
      displayName: displayName,
      bio: bio,
      photoUrl: photoUrl ?? user.photoUrl,
    );
    await _saveUserLocally();
    final synced = await _sync();
    notifyListeners();
    return synced;
  }

  /// Registra una visita già verificata con il GPS. [fromAdventure]: il
  /// posto è una tappa del "Programma Avventura" (vale 5 punti, una volta).
  /// Falso se il salvataggio nel database va ripetuto.
  Future<bool> recordVisit(String placeId, {bool fromAdventure = false}) async {
    final user = _user;
    if (user == null) return true;
    final now = DateTime.now();
    _user = user.copyWith(
      // La prima visita resta quella mostrata nella scheda del posto.
      visits: user.visits.containsKey(placeId)
          ? null
          : {...user.visits, placeId: now},
      // L'ultima serve alle sfide in corso.
      placeCheckIns: {...user.placeCheckIns, placeId: now},
      adventureVisits:
          fromAdventure && !user.adventureVisits.containsKey(placeId)
          ? {...user.adventureVisits, placeId: now}
          : null,
    );
    await _saveUserLocally();
    final synced = await _sync();
    notifyListeners();
    return synced;
  }

  /// Partecipazione a un evento verificata con il GPS (10 punti, una volta
  /// per evento).
  Future<bool> checkInEvent(String eventId) async {
    final user = _user;
    if (user == null || user.eventCheckIns.containsKey(eventId)) return true;
    _user = user.copyWith(
      eventCheckIns: {...user.eventCheckIns, eventId: DateTime.now()},
    );
    await _saveUserLocally();
    final synced = await _sync();
    notifyListeners();
    return synced;
  }

  /// Account amministratore: può eliminare qualsiasi post e ripulire i
  /// contenuti della vecchia demo. È un controllo dell'app: chi possiede la
  /// chiave JSONBin potrebbe comunque modificare i dati, quindi in produzione
  /// servirebbe un server.
  static const adminEmail = 'albaxx.0021@gmail.com';

  bool get isAdmin => _user?.email?.toLowerCase() == adminEmail;

  /// Segui o smetti di seguire. Se anche l'altro ti segue, diventate
  /// automaticamente "Amici": la relazione si calcola, non si salva.
  Future<void> toggleFollow(String userId) async {
    final user = _user;
    if (user == null || userId == user.id) return;
    final following = user.following.contains(userId)
        ? user.following.difference({userId})
        : {...user.following, userId};
    _user = user.copyWith(following: following);
    await _saveUserLocally();
    notifyListeners();
    await _sync();
  }

  /// Messinese o turista. Falso se il database va aggiornato più tardi.
  Future<bool> setUserType(UserType type) async {
    final user = _user;
    if (user == null) return false;
    _user = user.copyWith(userType: type);
    await _saveUserLocally();
    notifyListeners();
    return _sync();
  }

  Future<bool> setShowEmail(bool value) async {
    final user = _user;
    if (user == null) return false;
    _user = user.copyWith(showEmail: value);
    await _saveUserLocally();
    notifyListeners();
    return _sync();
  }

  Future<void> signOut() async {
    final user = _user;
    if (user == null) return;
    await auth.signOut(user);
    await _closeSession();
  }

  /// Cancella i dati dell'utente dal database e dal telefono. Se il database
  /// non risponde lancia un errore e non cancella nulla sul telefono.
  Future<void> deleteAccount() async {
    final user = _user;
    if (user == null) return;
    await store.deleteUserData(user.id);
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_privacyKey(user));
    await preferences.remove('${_privacyKey(user)}_date');
    await preferences.remove(_sensorsKey(user));
    await preferences.remove(_privateKey(user));
    if (user.isDemo) await preferences.remove(_guestKey);
    await auth.signOut(user);
    await _closeSession();
  }

  // --- Supporto ------------------------------------------------------------

  String _privacyKey(UserAccount user) => 'privacy_${user.id}';
  String _privateKey(UserAccount user) => 'private_interests_${user.id}';
  String _sensorsKey(UserAccount user) => 'sensors_${user.id}';

  Future<void> _closeSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_userKey);
    await preferences.remove(_pendingSyncKey);
    _user = null;
    _privacyAccepted = false;
    _sensorsAllowed = false;
    notifyListeners();
  }

  Future<void> _loadConsents() async {
    final user = _user;
    if (user == null) return;
    final preferences = await SharedPreferences.getInstance();
    _privacyAccepted =
        preferences.getInt(_privacyKey(user)) ==
        AppConstants.privacyPolicyVersion;
    _sensorsAllowed = preferences.getBool(_sensorsKey(user)) ?? false;
  }

  /// Chi ha già un profilo su JSONBin non ripete l'onboarding.
  Future<void> _loadRemoteProfile() async {
    final user = _user;
    if (user == null || user.onboardingCompleted) return;
    try {
      final remote = await store.fetchUser(user.id);
      if (remote == null) return;
      // Gli interessi privati non stanno nel database: si riprendono da qui.
      final preferences = await SharedPreferences.getInstance();
      final private = Interest.listFromJson({
        'items': preferences.getStringList(_privateKey(user)) ?? [],
      }, 'items');
      _user = remote.copyWith(
        interests: {...remote.interests, ...private},
        email: user.email,
      );
      await _saveUserLocally();
    } on JsonBinException {
      // Senza rete si prosegue con l'onboarding.
    }
  }

  Future<bool> _sync() async {
    final user = _user;
    if (user == null || !_privacyAccepted) return false;
    final preferences = await SharedPreferences.getInstance();
    try {
      await store.saveUser(user);
      await preferences.remove(_pendingSyncKey);
      return true;
    } on JsonBinException {
      await preferences.setBool(_pendingSyncKey, true);
      return false;
    }
  }

  Future<void> _saveUserLocally() async {
    final user = _user;
    if (user == null) return;
    final preferences = await SharedPreferences.getInstance();
    final text = jsonEncode(user.toJson());
    await preferences.setString(_userKey, text);
    if (user.isDemo) await preferences.setString(_guestKey, text);
  }

  static UserAccount? _decode(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! JsonMap) return null;
      final user = UserAccount.fromJson(json);
      return user.id.isEmpty ? null : user;
    } on FormatException {
      return null;
    }
  }
}
