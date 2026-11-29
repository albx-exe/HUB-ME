import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

/// Guida audio: legge il testo con la sintesi vocale del telefono, in
/// italiano. Funziona anche senza rete e non invia il testo a nessuno.
class AudioGuideButton extends StatefulWidget {
  const AudioGuideButton({super.key, required this.text});

  final String text;

  @override
  State<AudioGuideButton> createState() => _AudioGuideButtonState();
}

class _AudioGuideButtonState extends State<AudioGuideButton> {
  FlutterTts? _tts;
  bool _isSpeaking = false;

  Future<FlutterTts> _engine() async {
    final existing = _tts;
    if (existing != null) return existing;
    final tts = FlutterTts();
    await tts.setLanguage('it-IT');
    await tts.setSpeechRate(0.45);
    tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    return _tts = tts;
  }

  Future<void> _toggle() async {
    try {
      final tts = await _engine();
      if (_isSpeaking) {
        await tts.stop();
        setState(() => _isSpeaking = false);
      } else {
        setState(() => _isSpeaking = true);
        await tts.speak(widget.text);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSpeaking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sintesi vocale non disponibile su questo telefono.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _tts?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _toggle,
    icon: Icon(_isSpeaking ? Icons.stop_circle_outlined : Icons.volume_up),
    label: Text(
      _isSpeaking ? 'Ferma la guida audio' : 'Ascolta la guida audio',
    ),
  );
}
