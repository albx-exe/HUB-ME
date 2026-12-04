/// Configurazione delle API esterne.
///
/// Le chiavi non sono scritte nel codice: arrivano da `env.json` (escluso da
/// Git) al momento della compilazione:
///
///     flutter run --dart-define-from-file=env.json
///
/// Questo protegge il repository, NON l'APK: chi decompila l'app può estrarre
/// le chiavi. Per il prototipo si usano quindi chiavi gratuite, con permessi
/// minimi e revocabili. In produzione starebbero dietro un backend.
abstract final class ApiConfig {
  // --- JSONBin.io ---
  static const jsonBinBaseUrl = 'https://api.jsonbin.io/v3';

  /// Access Key con i soli permessi Read e Update sui bin.
  /// Non usare la Master Key, che dà accesso a tutto l'account.
  static const jsonBinAccessKey = String.fromEnvironment('JSONBIN_ACCESS_KEY');

  /// Un bin per raccolta: limita i conflitti tra scritture simultanee.
  static const usersBinId = String.fromEnvironment('JSONBIN_USERS_BIN_ID');
  static const postsBinId = String.fromEnvironment('JSONBIN_POSTS_BIN_ID');
  static const placesBinId = String.fromEnvironment('JSONBIN_PLACES_BIN_ID');
  static const itinerariesBinId = String.fromEnvironment(
    'JSONBIN_ITINERARIES_BIN_ID',
  );

  /// Facoltativo: bin `{"challenges": []}` per le sfide tra amici. Senza, le
  /// sfide restano sul telefono e gli amici non ricevono l'invito.
  static const challengesBinId = String.fromEnvironment(
    'JSONBIN_CHALLENGES_BIN_ID',
  );

  // --- Groq (endpoint compatibile OpenAI) ---
  static const groqBaseUrl = 'https://api.groq.com/openai/v1';
  static const groqApiKey = String.fromEnvironment('GROQ_API_KEY');

  /// Modello configurabile. Llama 3.1 e 3.3 sono stati ritirati dal piano
  /// gratuito di Groq il 16/08/2026: Groq indica GPT-OSS come sostituto.
  static const groqModel = String.fromEnvironment(
    'GROQ_MODEL',
    defaultValue: 'openai/gpt-oss-120b',
  );

  // --- Google Sign-In ---
  /// ID client OAuth di tipo "Applicazione web", richiesto su Android.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  // --- Cloudinary (foto e video degli utenti) ---
  /// Caricamento "unsigned" con un upload preset: nessun segreto nell'app,
  /// ma chiunque abbia l'APK può caricare file. Limita il preset a immagini e
  /// video e a una cartella dedicata.
  static const cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
  );
  static const cloudinaryUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
  );

  static bool get isCloudinaryConfigured =>
      cloudinaryCloudName.isNotEmpty && cloudinaryUploadPreset.isNotEmpty;

  // --- Controlli: senza chiavi l'app passa alla modalità demo locale ---
  static bool get isJsonBinConfigured =>
      jsonBinAccessKey.isNotEmpty &&
      usersBinId.isNotEmpty &&
      postsBinId.isNotEmpty &&
      itinerariesBinId.isNotEmpty;

  static bool get isGroqConfigured => groqApiKey.isNotEmpty;

  static bool get isGoogleConfigured => googleServerClientId.isNotEmpty;
}
