import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/audio_guide.dart';
import '../services/groq_service.dart';
import '../services/guide_translation_service.dart';
import '../services/speech_engine.dart';
import 'decor.dart';

/// Una frase (o un gruppo di frasi brevi) da pronunciare.
class GuideChunk {
  const GuideChunk({
    required this.section,
    required this.text,
    required this.start,
  });

  /// Indice della sezione in [AudioGuide.sections].
  final int section;
  final String text;

  /// Posizione del primo carattere nell'intera guida.
  final int start;
}

/// Velocità disponibili nel player.
const guideSpeeds = [0.8, 1.0, 1.25, 1.5];

/// Stato del player: frase corrente, riproduzione, velocità.
///
/// La guida è divisa in frasi pronunciate una alla volta: nessun limite di
/// lunghezza del motore vocale, pausa e ripresa precise e salti avanti e
/// indietro di una frase o di una sezione.
class AudioGuideController extends ChangeNotifier {
  AudioGuideController({required AudioGuide guide, SpeechEngine? engine})
    : _guide = guide,
      _engine = engine ?? FlutterSpeechEngine() {
    _chunks = _split(guide, _limit, _language);
    _engine.onProgress((offset) {
      if (_disposed) return;
      _offsetInChunk = offset;
      notifyListeners();
    });
  }

  AudioGuide _guide;
  AudioGuide get guide => _guide;
  final SpeechEngine _engine;

  GuideLanguage _language = GuideLanguage.it;
  GuideLanguage get language => _language;

  /// Lunghezza massima di un blocco: ben sotto il limite di Android.
  static const _chunkLimit = 320;
  int _limit = _chunkLimit;

  late List<GuideChunk> _chunks;
  List<GuideChunk> get chunks => _chunks;

  int _index = 0;
  int get index => _index;

  int _offsetInChunk = 0;
  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _finished = false;

  /// Vero quando la guida è arrivata in fondo.
  bool get finished => _finished;

  double _speed = 1;
  double get speed => _speed;

  String? _error;
  String? get error => _error;

  bool _ready = false;
  bool _disposed = false;

  /// Cambia a ogni pausa o salto: il ciclo di lettura vecchio si ferma.
  int _generation = 0;

  int get totalLength =>
      _chunks.isEmpty ? 0 : _chunks.last.start + _chunks.last.text.length;

  GuideChunk? get current =>
      _chunks.isEmpty ? null : _chunks[_index.clamp(0, _chunks.length - 1)];

  int get currentSection => current?.section ?? 0;

  /// Da 0 a 1 sull'intera guida.
  double get progress {
    final chunk = current;
    if (chunk == null || totalLength == 0) return 0;
    if (_finished) return 1;
    final offset = _offsetInChunk.clamp(0, chunk.text.length);
    return (chunk.start + offset) / totalLength;
  }

  Duration get elapsed => _duration(progress * totalLength);
  Duration get total => _duration(totalLength.toDouble());

  Duration _duration(double characters) =>
      Duration(seconds: (characters / (14 * _speed)).round());

  static List<GuideChunk> _split(
    AudioGuide guide,
    int limit,
    GuideLanguage language,
  ) {
    final chunks = <GuideChunk>[];
    var start = 0;
    for (final (index, section) in guide.sections.indexed) {
      // Il titolo della sezione apre la lettura, come in una vera guida.
      for (final text in [
        '${section.kind.labelIn(language)}.',
        ...splitForSpeech(section.text, maxLength: limit),
      ]) {
        chunks.add(GuideChunk(section: index, text: text, start: start));
        start += text.length + 1;
      }
    }
    return chunks;
  }

  Future<bool> _ensureReady() async {
    if (_ready) return true;
    try {
      await _engine.init();
      final max = await _engine.maxInputLength();
      if (max != null && max > 20 && max < _chunkLimit) {
        _limit = max - 10;
        _chunks = _split(_guide, _limit, _language);
      }
      await _engine.setSpeed(_speed);
      if (_language != GuideLanguage.it &&
          !await _engine.setLanguage(_language.ttsCode)) {
        throw StateError('voce ${_language.ttsCode} assente');
      }
      _ready = true;
      return true;
    } catch (error) {
      debugPrint('Sintesi vocale non disponibile: $error');
      _error = 'Sintesi vocale non disponibile su questo telefono.';
      _isPlaying = false;
      _notify();
      return false;
    }
  }

  /// Passa alla guida [translated] nella lingua [language], dall'inizio.
  /// Restituisce un messaggio se il telefono non ha la voce di quella lingua
  /// (la guida resta allora quella di prima).
  Future<String?> setLanguage(
    GuideLanguage language,
    AudioGuide translated,
  ) async {
    if (language == _language && identical(translated, _guide)) return null;
    final wasPlaying = _isPlaying;
    await stop();
    if (_ready && !await _engine.setLanguage(language.ttsCode)) {
      await _engine.setLanguage(_language.ttsCode);
      return 'Il telefono non ha una voce in ${language.nativeName}: '
          'installala dalle impostazioni della sintesi vocale.';
    }
    _language = language;
    _guide = translated;
    _chunks = _split(translated, _limit, language);
    _error = null;
    _notify();
    if (wasPlaying) await play();
    return null;
  }

  Future<void> play() async {
    if (_isPlaying || _chunks.isEmpty) return;
    if (_finished) {
      _finished = false;
      _index = 0;
    }
    _isPlaying = true;
    _error = null;
    _notify();
    if (!await _ensureReady()) return;
    unawaited(_run(++_generation));
  }

  Future<void> _run(int generation) async {
    while (_isPlaying && generation == _generation && !_disposed) {
      if (_index >= _chunks.length) {
        _isPlaying = false;
        _finished = true;
        _index = _chunks.length - 1;
        _notify();
        return;
      }
      _offsetInChunk = 0;
      _notify();
      try {
        await _engine.speak(_chunks[_index].text);
      } catch (_) {
        _error = 'La lettura si è interrotta. Riprova.';
        _isPlaying = false;
        _notify();
        return;
      }
      if (generation != _generation || !_isPlaying) return;
      _index++;
    }
  }

  Future<void> pause() async {
    if (!_isPlaying) return;
    _isPlaying = false;
    _generation++;
    _notify();
    await _engine.stop();
  }

  Future<void> toggle() => _isPlaying ? pause() : play();

  /// Ferma e torna all'inizio.
  Future<void> stop() async {
    _isPlaying = false;
    _finished = false;
    _generation++;
    _index = 0;
    _offsetInChunk = 0;
    _notify();
    await _engine.stop();
  }

  /// Va al blocco [index] e, se stava leggendo, continua da lì.
  Future<void> jumpTo(int index) async {
    if (_chunks.isEmpty) return;
    final wasPlaying = _isPlaying;
    _generation++;
    _isPlaying = false;
    _finished = false;
    _index = index.clamp(0, _chunks.length - 1);
    _offsetInChunk = 0;
    _notify();
    if (wasPlaying) {
      await _engine.stop();
      await play();
    }
  }

  Future<void> nextSentence() => jumpTo(_index + 1);

  Future<void> previousSentence() => jumpTo(_index - 1);

  /// Inizio della sezione [section].
  Future<void> jumpToSection(int section) {
    final target = _chunks.indexWhere((chunk) => chunk.section == section);
    return target < 0 ? Future.value() : jumpTo(target);
  }

  Future<void> nextSection() {
    final next = currentSection + 1;
    return next >= guide.sections.length ? Future.value() : jumpToSection(next);
  }

  /// Come nei lettori musicali: se la sezione è iniziata da poco torna alla
  /// precedente, altrimenti riparte dall'inizio di quella corrente.
  Future<void> previousSection() {
    final first = _chunks.indexWhere(
      (chunk) => chunk.section == currentSection,
    );
    if (_index - first <= 1 && currentSection > 0) {
      return jumpToSection(currentSection - 1);
    }
    return jumpTo(first);
  }

  /// Salta al punto [fraction] (da 0 a 1) della guida.
  Future<void> seek(double fraction) {
    final target = fraction.clamp(0.0, 1.0) * totalLength;
    final index = _chunks.lastIndexWhere((chunk) => chunk.start <= target);
    return jumpTo(index < 0 ? 0 : index);
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    _notify();
    if (!_ready) return;
    await _engine.setSpeed(speed);
    // La nuova velocità vale dalla frase successiva: si riparte da questa.
    if (_isPlaying) await jumpTo(_index);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _isPlaying = false;
    _engine.dispose();
    super.dispose();
  }
}

String _clock(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

String _speedLabel(double speed) =>
    '${speed.toString().replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')}x';

/// Riquadro "Audioguida" nella scheda del luogo: sezioni, durata e pulsante
/// per aprire il player.
class AudioGuideCard extends StatelessWidget {
  const AudioGuideCard({
    super.key,
    required this.guide,
    required this.title,
    this.placeId,
    this.engineFactory,
  });

  final AudioGuide guide;
  final String title;

  /// Per conservare le traduzioni sul telefono.
  final String? placeId;

  /// Nei test: motore vocale finto.
  final SpeechEngine Function()? engineFactory;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final minutes = (guide.estimatedDuration().inSeconds / 60).ceil();
    return Container(
      decoration: BoxDecoration(
        gradient: decorative ? AppColors.seaGradient : null,
        color: decorative ? null : Colors.black,
        borderRadius: BorderRadius.circular(24),
        border: decorative
            ? null
            : Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
        boxShadow: softShadow(context),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.headphones, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Audioguida',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Sora',
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      '${guide.sections.length} capitoli · circa $minutes min',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final section in guide.sections)
                HubPill(
                  label: section.kind.label,
                  icon: section.kind.icon,
                  onPhoto: true,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: decorative
                    ? Colors.white
                    : Theme.of(context).colorScheme.primary,
                foregroundColor: decorative ? AppColors.deepSea : Colors.black,
              ),
              onPressed: () => showAudioGuidePlayer(
                context,
                guide: guide,
                title: title,
                placeId: placeId,
                engine: engineFactory?.call(),
              ),
              icon: const Icon(Icons.play_circle_fill),
              label: const Text('Ascolta la guida'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Apre il player in un pannello dal basso. Chiudendolo la voce si ferma.
Future<void> showAudioGuidePlayer(
  BuildContext context, {
  required AudioGuide guide,
  required String title,
  String? placeId,
  SpeechEngine? engine,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => AudioGuidePlayer(
    guide: guide,
    title: title,
    placeId: placeId,
    engine: engine,
  ),
);

class AudioGuidePlayer extends StatefulWidget {
  const AudioGuidePlayer({
    super.key,
    required this.guide,
    required this.title,
    this.placeId,
    this.engine,
    this.translator,
  });

  /// Guida originale, in italiano.
  final AudioGuide guide;
  final String title;
  final String? placeId;
  final SpeechEngine? engine;

  /// Nei test: traduttore finto. Altrimenti si usa Groq dall'app.
  final GuideTranslationService? translator;

  @override
  State<AudioGuidePlayer> createState() => _AudioGuidePlayerState();
}

class _AudioGuidePlayerState extends State<AudioGuidePlayer> {
  late final AudioGuideController _controller = AudioGuideController(
    guide: widget.guide,
    engine: widget.engine,
  )..addListener(_onChange);

  bool _showTranscript = true;
  final _sectionKeys = <int, GlobalKey>{};

  /// Lingua in caricamento (traduzione in corso); null se nessuna.
  GuideLanguage? _loading;

  /// Avviso sulla lingua (traduzione o voce non disponibili).
  String? _languageNotice;

  Future<void> _changeLanguage(GuideLanguage language) async {
    if (_loading != null || language == _controller.language) return;
    setState(() {
      _loading = language;
      _languageNotice = null;
    });
    final translator =
        widget.translator ??
        GuideTranslationService(context.read<GroqService>());
    final translated = await translator.translate(
      widget.placeId ?? widget.title,
      widget.guide,
      language,
    );
    if (!mounted) return;
    String? notice;
    if (translated == null) {
      notice =
          'Traduzione in ${language.nativeName} non disponibile: serve la '
          'connessione la prima volta. La guida resta in '
          '${_controller.language.nativeName}.';
    } else {
      notice = await _controller.setLanguage(language, translated);
    }
    if (!mounted) return;
    setState(() {
      _loading = null;
      _languageNotice = notice;
    });
  }

  int _shownSection = -1;

  void _onChange() {
    final section = _controller.currentSection;
    if (section != _shownSection && _showTranscript) {
      _shownSection = section;
      // La trascrizione segue la sezione che si sta ascoltando.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _sectionKeys[section]?.currentContext;
        if (target != null && target.mounted) {
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 350),
            alignment: 0.05,
          );
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Parte subito: chi apre il player vuole ascoltare.
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.play());
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.88),
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: _PlayerHeader(
                controller: _controller,
                title: widget.title,
              ),
            ),
            if (_controller.error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(Icons.volume_off, color: context.alert),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error,
                          style: TextStyle(color: context.alert),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _LanguagePicker(
                selected: _controller.language,
                loading: _loading,
                onSelected: _changeLanguage,
              ),
            ),
            if (_languageNotice case final notice?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    notice,
                    style: TextStyle(color: context.alert, fontSize: 13),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: _ProgressBar(controller: _controller),
            ),
            _Controls(controller: _controller),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SpeedAndTranscript(
                controller: _controller,
                showTranscript: _showTranscript,
                onToggleTranscript: () =>
                    setState(() => _showTranscript = !_showTranscript),
              ),
            ),
            if (_showTranscript)
              Flexible(
                child: _Transcript(controller: _controller, keys: _sectionKeys),
              )
            else
              const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Selettore della lingua: italiano, inglese, francese, spagnolo.
class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({
    required this.selected,
    required this.loading,
    required this.onSelected,
  });

  final GuideLanguage selected;
  final GuideLanguage? loading;
  final ValueChanged<GuideLanguage> onSelected;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Lingua della guida',
    child: Row(
      children: [
        Icon(Icons.translate, size: 20, color: context.muted),
        const SizedBox(width: 8),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final language in GuideLanguage.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tooltip(
                      message: language.nativeName,
                      child: FilterPill(
                        label: loading == language
                            ? '${language.short} …'
                            : language.short,
                        selected: selected == language,
                        onTap: () => onSelected(language),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader({required this.controller, required this.title});

  final AudioGuideController controller;
  final String title;

  @override
  Widget build(BuildContext context) {
    final sections = controller.guide.sections;
    final section = sections[controller.currentSection];
    return Row(
      children: [
        IconBubble(section.kind.icon, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Capitolo ${controller.currentSection + 1} di '
                  '${sections.length}: ${section.kind.labelIn(controller.language)}',
                  style: TextStyle(color: context.muted),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatefulWidget {
  const _ProgressBar({required this.controller});

  final AudioGuideController controller;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  /// Posizione mentre si trascina il cursore.
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final total = controller.totalLength;
    // Tacche all'inizio di ogni sezione.
    final marks = [
      for (final (index, chunk) in controller.chunks.indexed)
        if (index > 0 && chunk.section != controller.chunks[index - 1].section)
          chunk.start / total,
    ];
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Slider(
              value: (_drag ?? controller.progress).clamp(0, 1),
              onChanged: (value) => setState(() => _drag = value),
              onChangeEnd: (value) {
                setState(() => _drag = null);
                controller.seek(value);
              },
              semanticFormatterCallback: (value) =>
                  '${(value * 100).round()} per cento',
            ),
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: LayoutBuilder(
                  builder: (context, constraints) => SizedBox(
                    height: 14,
                    child: Stack(
                      children: [
                        for (final mark in marks)
                          Positioned(
                            left: constraints.maxWidth * mark - 1.5,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              width: 3,
                              color: context.decorative
                                  ? AppColors.lavender
                                  : context.ink,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Text(
                _clock(controller.elapsed),
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
              const Spacer(),
              Text(
                '~${_clock(controller.total)}',
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller});

  final AudioGuideController controller;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: 'Capitolo precedente',
            onPressed: controller.previousSection,
            icon: const Icon(Icons.skip_previous_rounded, size: 30),
          ),
          IconButton(
            tooltip: 'Frase precedente',
            onPressed: controller.previousSentence,
            icon: const Icon(Icons.replay_rounded, size: 28),
          ),
          Semantics(
            button: true,
            label: controller.isPlaying ? 'Pausa' : 'Riproduci',
            child: GestureDetector(
              onTap: controller.toggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: decorative
                      ? (controller.isPlaying
                            ? AppColors.violetGradient
                            : AppColors.seaGradient)
                      : null,
                  color: decorative ? null : scheme.primary,
                  boxShadow: softShadow(context),
                ),
                child: Icon(
                  controller.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 40,
                  color: decorative ? Colors.white : scheme.onPrimary,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Frase successiva',
            onPressed: controller.nextSentence,
            icon: const Icon(Icons.forward_rounded, size: 28),
          ),
          IconButton(
            tooltip: 'Capitolo successivo',
            onPressed: controller.nextSection,
            icon: const Icon(Icons.skip_next_rounded, size: 30),
          ),
          IconButton(
            tooltip: 'Stop',
            onPressed: controller.stop,
            icon: const Icon(Icons.stop_rounded, size: 28),
          ),
        ],
      ),
    );
  }
}

class _SpeedAndTranscript extends StatelessWidget {
  const _SpeedAndTranscript({
    required this.controller,
    required this.showTranscript,
    required this.onToggleTranscript,
  });

  final AudioGuideController controller;
  final bool showTranscript;
  final VoidCallback onToggleTranscript;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      Semantics(
        label: 'Velocità di lettura',
        child: Wrap(
          spacing: 6,
          children: [
            for (final speed in guideSpeeds)
              FilterPill(
                label: _speedLabel(speed),
                selected: controller.speed == speed,
                onTap: () => controller.setSpeed(speed),
              ),
          ],
        ),
      ),
      TextButton.icon(
        onPressed: onToggleTranscript,
        icon: Icon(showTranscript ? Icons.subtitles_off : Icons.subtitles),
        label: Text(showTranscript ? 'Nascondi testo' : 'Mostra testo'),
      ),
    ],
  );
}

/// Trascrizione completa: la sezione e la frase in ascolto sono evidenziate;
/// un tocco su una frase la fa leggere da lì.
class _Transcript extends StatelessWidget {
  const _Transcript({required this.controller, required this.keys});

  final AudioGuideController controller;
  final Map<int, GlobalKey> keys;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final highlight = decorative
        ? AppColors.lavender.withValues(alpha: context.isDark ? 0.30 : 0.35)
        : Theme.of(context).colorScheme.primary;
    final sections = controller.guide.sections;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      shrinkWrap: true,
      children: [
        for (final (index, section) in sections.indexed)
          Container(
            key: keys.putIfAbsent(index, GlobalKey.new),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: index == controller.currentSection
                  ? context.accent.withValues(alpha: decorative ? 0.10 : 0)
                  : null,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: index == controller.currentSection
                    ? context.accent
                    : context.outline,
                width: index == controller.currentSection ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => controller.jumpToSection(index),
                  child: Row(
                    children: [
                      Icon(section.kind.icon, size: 20, color: context.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          section.kind.labelIn(controller.language),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  children: [
                    for (final (chunkIndex, chunk) in controller.chunks.indexed)
                      if (chunk.section == index &&
                          chunk.text !=
                              '${section.kind.labelIn(controller.language)}.')
                        GestureDetector(
                          onTap: () => controller.jumpTo(chunkIndex),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: chunkIndex == controller.index
                                  ? highlight
                                  : null,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${chunk.text} ',
                              style: TextStyle(
                                height: 1.5,
                                fontSize: 15,
                                color:
                                    chunkIndex == controller.index &&
                                        !decorative
                                    ? Colors.black
                                    : null,
                                fontWeight: chunkIndex == controller.index
                                    ? FontWeight.w700
                                    : null,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
