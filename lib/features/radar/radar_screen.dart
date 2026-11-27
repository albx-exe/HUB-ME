import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/radar.dart';
import '../../providers/session_provider.dart';
import '../../services/atm_service.dart';
import '../../services/seed_data_service.dart';
import '../../services/sensor_radar_service.dart';
import '../../widgets/hub_map.dart';
import '../navigation/navigation_screen.dart';
import 'radar_view.dart';

/// Radar Bussola Hub-ME: GPS + bussola + giroscopio.
class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key});

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

/// Automatica segue l'inclinazione; le altre due sono scelte a mano.
enum _ViewMode { auto, radar, map }

class _RadarScreenState extends State<RadarScreen>
    with WidgetsBindingObserver {
  final _service = SensorRadarService();
  final _map = MapController();

  List<RadarTarget> _targets = [];
  final Set<RadarTargetType> _types = {...RadarTargetType.values};
  double _range = SensorRadarService.defaultRangeMeters;
  _ViewMode _mode = _ViewMode.auto;
  bool _useDemoPosition = false;
  bool _mapReady = false;
  bool _hasCentered = false;
  RadarStartResult? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _service.addListener(_centerMapOnce);
    _loadTargets();
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.dispose();
    _map.dispose();
    super.dispose();
  }

  /// App in secondo piano: sensori spenti (privacy e batteria).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _service.stop();
    // Non riaccenderli se sopra il radar è aperta un'altra schermata.
    final isOnTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (state == AppLifecycleState.resumed && isOnTop) _start();
  }

  Future<void> _loadTargets() async {
    final seed = context.read<SeedDataService>();
    final atm = context.read<AtmService>();
    final now = DateTime.now();
    final places = await seed.loadPlaces();
    final events = await seed.loadEvents();
    final stops = await atm.getStops();
    if (!mounted) return;
    _targets = [
      for (final place in places)
        RadarTarget(
          id: place.id,
          type: RadarTargetType.place,
          title: place.name,
          position: place.position,
        ),
      for (final event in events)
        if (!event.isPastAt(now))
          RadarTarget(
            id: event.id,
            type: RadarTargetType.event,
            title: event.isDemo ? '${event.title} (demo)' : event.title,
            position: event.position,
          ),
      for (final stop in stops)
        RadarTarget(
          id: stop.id,
          type: RadarTargetType.atmStop,
          title: 'Fermata ${stop.name}',
          position: stop.position,
        ),
    ];
    _applyFilters();
  }

  void _applyFilters() => _service.setTargets(
        _targets.where((target) => _types.contains(target.type)).toList(),
        rangeMeters: _range,
      );

  Future<void> _start() async {
    final result = await _service.start(
      privacyConsent: context.read<SessionProvider>().sensorsAllowed,
      demoPosition: _useDemoPosition ? AppConstants.messinaCenter : null,
    );
    if (!mounted || result == RadarStartResult.cancelled) return;
    setState(() =>
        _problem = result == RadarStartResult.started ? null : result);
  }

  void _setDemoPosition(bool value) {
    _service.stop();
    setState(() {
      _useDemoPosition = value;
      _hasCentered = false;
    });
    _start();
  }

  Future<void> _grantConsent() async {
    final session = context.read<SessionProvider>();
    final granted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Consenso a GPS e sensori'),
        content: const Text(
          'Il radar usa posizione, bussola e giroscopio solo mentre è aperto. '
          'I dati dei sensori non vengono salvati. Puoi revocare il consenso '
          'dal profilo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Non ora'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Acconsento'),
          ),
        ],
      ),
    );
    if (granted != true) return;
    await session.setSensorsAllowed(true);
    if (mounted) await _start();
  }

  void _centerMapOnce() {
    final position = _service.state.userPosition;
    if (position == null || !_mapReady || _hasCentered) return;
    _hasCentered = true;
    _map.move(position, 15.5);
  }

  Future<void> _openTarget(RadarReading reading) async {
    final origin = _service.state.userPosition;
    final navigate = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(reading.target.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('${formatDistance(reading.distanceMeters)} · '
                  '${cardinal(reading.bearing)}'),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.public),
                  label: const Text('Portami qui'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (navigate != true || !mounted) return;
    _service.stop();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NavigationScreen(
          title: reading.target.title,
          destination: reading.target.position,
          origin: origin,
        ),
      ),
    );
    if (mounted) await _start();
  }

  @override
  Widget build(BuildContext context) {
    // Consenso revocato dal profilo: il radar si spegne subito.
    final allowed =
        context.select<SessionProvider, bool>((s) => s.sensorsAllowed);
    if (!allowed) {
      _service.stop();
      return _Message(
        icon: Icons.shield_outlined,
        text: 'Per il Radar Bussola serve il tuo consenso a GPS, bussola e '
            'giroscopio.',
        action: 'Attiva il radar',
        onPressed: _grantConsent,
      );
    }
    final problem = _problem;
    if (problem != null) return _buildProblem(problem);
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) => _buildRadar(_service.state),
    );
  }

  Widget _buildProblem(RadarStartResult problem) {
    final (text, action, onPressed) = switch (problem) {
      RadarStartResult.locationServiceOff => (
          'La posizione del telefono è disattivata.',
          'Apri impostazioni',
          () async {
            await Geolocator.openLocationSettings();
          },
        ),
      RadarStartResult.permissionDeniedForever => (
          'Il permesso alla posizione è bloccato nelle impostazioni.',
          'Apri impostazioni',
          () async {
            await Geolocator.openAppSettings();
          },
        ),
      _ => (
          'Il radar ha bisogno del permesso alla posizione.',
          'Riprova',
          _start,
        ),
    };
    return _Message(
      icon: Icons.location_off_outlined,
      text: text,
      action: action,
      onPressed: onPressed,
      secondary: 'Usa una posizione demo',
      onSecondary: () => _setDemoPosition(true),
    );
  }

  /// Le fermate ATM sono centinaia: se ne mostrano solo le più vicine.
  static const _maxStops = 8;

  RadarState _declutter(RadarState state) {
    var stops = 0;
    return RadarState(
      userPosition: state.userPosition,
      heading: state.heading,
      pitch: state.pitch,
      view: state.view,
      mapBlend: state.mapBlend,
      readings: [
        for (final reading in state.readings)
          if (reading.target.type != RadarTargetType.atmStop ||
              stops++ < _maxStops)
            reading,
      ],
    );
  }

  Widget _buildRadar(RadarState raw) {
    final state = _declutter(raw);
    final blend = switch (_mode) {
      _ViewMode.auto => state.mapBlend,
      _ViewMode.radar => 0.0,
      _ViewMode.map => 1.0,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        // Sempre montata, ma senza segnaposto quando è coperta dal radar.
        _buildMap(state, isVisible: blend > 0),
        if (blend < 1)
          IgnorePointer(
            ignoring: blend > 0.5,
            child: Opacity(
              opacity: 1 - blend,
              child: RadarSightView(
                state: state,
                rangeMeters: _range,
                onTap: _openTarget,
              ),
            ),
          ),
        Positioned(left: 8, right: 8, top: 8, child: _buildControls()),
        Positioned(
          left: 8,
          right: 8,
          bottom: 22,
          child: _SensorBar(state: state, isDemoPosition: _useDemoPosition),
        ),
      ],
    );
  }

  Widget _buildMap(RadarState state, {required bool isVisible}) {
    final position = state.userPosition;
    return HubMap(
      controller: _map,
      center: position ?? AppConstants.messinaCenter,
      onReady: () {
        _mapReady = true;
        _centerMapOnce();
      },
      markers: [
        for (final reading in isVisible ? state.readings : const <RadarReading>[])
          Marker(
            point: reading.target.position,
            width: 30,
            height: 30,
            child: Semantics(
              button: true,
              label: reading.target.title,
              child: GestureDetector(
                onTap: () => _openTarget(reading),
                child: MapDot(
                  icon: radarIcons[reading.target.type]!,
                  color: radarColors[reading.target.type]!,
                  size: 30,
                ),
              ),
            ),
          ),
        if (position != null)
          Marker(
            point: position,
            width: 44,
            height: 44,
            child: Transform.rotate(
              angle: (state.heading ?? 0) * math.pi / 180,
              child: const Icon(Icons.navigation,
                  size: 36, color: AppColors.messinaRed),
            ),
          ),
      ],
    );
  }

  Widget _buildControls() => Row(
        children: [
          SegmentedButton<_ViewMode>(
            style: SegmentedButton.styleFrom(
              backgroundColor: context.card,
              selectedBackgroundColor: AppColors.citrus,
              selectedForegroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
            ),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _ViewMode.auto, label: Text('Auto')),
              ButtonSegment(
                value: _ViewMode.radar,
                icon: Icon(Icons.explore, semanticLabel: 'Radar'),
              ),
              ButtonSegment(
                value: _ViewMode.map,
                icon: Icon(Icons.map, semanticLabel: 'Mappa'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (value) => setState(() {
              _mode = value.first;
              _hasCentered = false;
            }),
          ),
          const Spacer(),
          IconButton.filled(
            tooltip: 'Filtri del radar',
            onPressed: _openFilters,
            icon: const Icon(Icons.tune),
          ),
        ],
      );

  Future<void> _openFilters() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
          builder: (context, refresh) {
            void change(VoidCallback action) {
              refresh(action);
              setState(_applyFilters);
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (type, label) in const [
                      (RadarTargetType.place, 'Luoghi'),
                      (RadarTargetType.event, 'Eventi'),
                      (RadarTargetType.atmStop, 'Fermate ATM'),
                    ])
                      CheckboxListTile(
                        title: Text(label),
                        secondary:
                            Icon(radarIcons[type], color: radarColors[type]),
                        value: _types.contains(type),
                        onChanged: (value) => change(() => value == true
                            ? _types.add(type)
                            : _types.remove(type)),
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final km in const [1, 5, 20, 80])
                          ChoiceChip(
                            label: Text('$km km'),
                            selected: _range == km * 1000,
                            onSelected: (_) =>
                                change(() => _range = km * 1000),
                          ),
                      ],
                    ),
                    SwitchListTile(
                      title: const Text('Posizione demo: Piazza Duomo'),
                      subtitle: const Text('Per provare fuori Messina'),
                      value: _useDemoPosition,
                      onChanged: (value) =>
                          refresh(() => _setDemoPosition(value)),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

/// Valori dal vivo: mostrano alla giuria i tre sensori al lavoro.
class _SensorBar extends StatelessWidget {
  const _SensorBar({required this.state, required this.isDemoPosition});

  final RadarState state;
  final bool isDemoPosition;

  @override
  Widget build(BuildContext context) {
    final heading = state.heading;
    final pitch = state.pitch;
    final gps = isDemoPosition
        ? 'demo'
        : state.userPosition == null
            ? 'ricerca…'
            : 'attivo';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'GPS $gps  ·  '
        'Bussola ${heading == null ? '–' : '${heading.round() % 360}°'}  ·  '
        'Inclinazione ${pitch == null ? '–' : '${pitch.round()}°'}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.action,
    required this.onPressed,
    this.secondary,
    this.onSecondary,
  });

  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onPressed;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final other = secondary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: AppColors.sea),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(onPressed: onPressed, child: Text(action)),
            if (other != null)
              TextButton(onPressed: onSecondary, child: Text(other)),
          ],
        ),
      ),
    );
  }
}
