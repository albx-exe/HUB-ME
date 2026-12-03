import 'package:material_ui/material_ui.dart';

import '../core/utils/json_utils.dart';

/// Le quattro parti di ogni audioguida, sempre in questo ordine.
enum GuideSectionKind {
  history('Storia e contesto', Icons.history_edu, 'history'),
  details('Cosa osservare', Icons.visibility_outlined, 'details'),
  legends('Curiosità e leggende', Icons.auto_stories_outlined, 'legends'),
  tips('Consiglio pratico', Icons.tips_and_updates_outlined, 'tips');

  const GuideSectionKind(this.label, this.icon, this.jsonKey);

  final String label;
  final IconData icon;

  /// Chiave nel JSON dei luoghi (`audioGuide.history`, …).
  final String jsonKey;
}

class GuideSection {
  const GuideSection(this.kind, this.text);

  final GuideSectionKind kind;
  final String text;
}

/// Testo strutturato dell'audioguida di un luogo.
class AudioGuide {
  const AudioGuide(this.sections);

  /// Solo le sezioni con del testo, nell'ordine di [GuideSectionKind].
  final List<GuideSection> sections;

  bool get isEmpty => sections.isEmpty;

  /// Caratteri totali: servono per la durata stimata.
  int get length =>
      sections.fold(0, (sum, section) => sum + section.text.length);

  /// Durata stimata alla velocità indicata (circa 14 caratteri al secondo).
  Duration estimatedDuration([double speed = 1]) =>
      Duration(seconds: (length / (14 * speed)).round());

  /// null se il JSON non contiene nessuna sezione.
  static AudioGuide? fromJson(Object? json) {
    if (json is! JsonMap) return null;
    final sections = [
      for (final kind in GuideSectionKind.values)
        if (readString(json, kind.jsonKey).trim() case final text
            when text.isNotEmpty)
          GuideSection(kind, text),
    ];
    return sections.isEmpty ? null : AudioGuide(sections);
  }

  JsonMap toJson() => {
    for (final section in sections) section.kind.jsonKey: section.text,
  };
}

/// Spezza un testo lungo in frasi, poi le unisce fino a [maxLength]
/// caratteri. Così la sintesi vocale non taglia i testi lunghi (Android
/// accetta al massimo circa 4000 caratteri per volta) e si può saltare
/// avanti e indietro di una frase.
List<String> splitForSpeech(String text, {int maxLength = 320}) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return const [];
  // Fine frase: . ! ? … seguiti da uno spazio.
  final sentences = clean
      .split(RegExp(r'(?<=[.!?…])\s+'))
      .where((sentence) => sentence.isNotEmpty);
  final chunks = <String>[];
  for (final sentence in sentences) {
    if (sentence.length <= maxLength) {
      chunks.add(sentence);
      continue;
    }
    // Frase troppo lunga: si divide tra una parola e l'altra.
    var current = '';
    for (final word in sentence.split(' ')) {
      final candidate = current.isEmpty ? word : '$current $word';
      if (candidate.length > maxLength && current.isNotEmpty) {
        chunks.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }
    if (current.isNotEmpty) chunks.add(current);
  }
  return chunks;
}
