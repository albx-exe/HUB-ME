import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/json_utils.dart';
import '../models/audio_guide.dart';
import 'groq_service.dart';

/// Audioguida nelle altre lingue.
///
/// I testi sono scritti in italiano; per inglese, francese e spagnolo si
/// traducono una volta con l'AI (Groq) e si conservano sul telefono, così
/// dopo la prima volta la guida funziona anche senza rete.
class GuideTranslationService {
  GuideTranslationService(this._groq);

  final GroqService _groq;

  /// Cambia se cambiano i testi: le vecchie traduzioni non si usano più.
  static const _version = 1;

  String _key(String placeId, GuideLanguage language) =>
      'guide_v${_version}_${placeId}_${language.name}';

  /// La guida in [language]; null se la traduzione non è disponibile (niente
  /// rete o AI non configurata).
  Future<AudioGuide?> translate(
    String placeId,
    AudioGuide guide,
    GuideLanguage language,
  ) async {
    if (language == GuideLanguage.it) return guide;
    final preferences = await SharedPreferences.getInstance();
    final key = _key(placeId, language);
    final cached = preferences.getString(key);
    if (cached != null) {
      try {
        final json = jsonDecode(cached);
        if (json is JsonMap) {
          final restored = AudioGuide.fromJson(json);
          if (restored != null &&
              restored.sections.length == guide.sections.length) {
            return restored;
          }
        }
      } on FormatException {
        // Copia rovinata: si traduce di nuovo.
      }
    }
    final translated = await _groq.translateGuide(
      sections: {
        for (final section in guide.sections)
          section.kind.jsonKey: section.text,
      },
      language: language.nativeName,
    );
    if (translated == null) return null;
    final result = AudioGuide.fromJson(translated);
    if (result == null) return null;
    await preferences.setString(key, jsonEncode(result.toJson()));
    return result;
  }
}
