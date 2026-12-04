import 'package:flutter_tts/flutter_tts.dart';

/// Sintesi vocale vista dall'audioguida; nei test si sostituisce con una
/// finta che non usa il telefono.
abstract class SpeechEngine {
  /// Prepara la voce italiana. Lancia un'eccezione se la sintesi vocale non
  /// è disponibile.
  Future<void> init();

  /// Pronuncia [text] e termina quando la frase è finita o è stata fermata.
  Future<void> speak(String text);

  Future<void> stop();

  /// [speed] 1 = velocità naturale.
  Future<void> setSpeed(double speed);

  /// Voce della lingua indicata (es. "en-GB"). Falso se il telefono non ha
  /// una voce per quella lingua.
  Future<bool> setLanguage(String code);

  /// Posizione (in caratteri) dentro la frase che si sta leggendo.
  void onProgress(void Function(int offset) callback);

  /// Caratteri massimi accettati per volta; null se non si sa.
  Future<int?> maxInputLength();

  Future<void> dispose();
}

/// Sintesi vocale del telefono: funziona senza rete e non invia il testo a
/// nessun server.
class FlutterSpeechEngine implements SpeechEngine {
  final FlutterTts _tts = FlutterTts();
  void Function(int offset)? _onProgress;

  /// flutter_tts: 0,5 è la velocità normale su Android e iOS. Un po' meno
  /// risulta più naturale per una guida.
  static const _naturalRate = 0.47;

  @override
  Future<void> init() async {
    await _tts.setLanguage('it-IT');
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(_naturalRate);
    // speak() attende la fine della frase: si passa alla successiva solo
    // dopo, senza riempire la coda del motore.
    await _tts.awaitSpeakCompletion(true);
    try {
      // iOS: si sente anche con il telefono in silenzioso.
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.duckOthers,
      ]);
    } catch (_) {
      // Non è iOS.
    }
    _tts.setProgressHandler((text, start, end, word) => _onProgress?.call(end));
  }

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> stop() => _tts.stop();

  @override
  Future<bool> setLanguage(String code) async {
    try {
      final available = await _tts.isLanguageAvailable(code);
      if (available == false) return false;
      await _tts.setLanguage(code);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setSpeed(double speed) =>
      _tts.setSpeechRate((_naturalRate * speed).clamp(0.1, 1.0));

  @override
  void onProgress(void Function(int offset) callback) => _onProgress = callback;

  @override
  Future<int?> maxInputLength() async {
    try {
      return await _tts.getMaxSpeechInputLength;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() => _tts.stop();
}
