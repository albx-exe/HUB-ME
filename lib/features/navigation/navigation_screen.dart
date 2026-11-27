import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/geo_utils.dart';
import '../../models/atm.dart';
import '../../providers/session_provider.dart';
import '../../services/atm_service.dart';
import '../../services/location_service.dart';
import '../../widgets/hub_map.dart';
import 'line_map_screen.dart';

/// Navigazione verso un luogo con scelta del mezzo.
class NavigationScreen extends StatefulWidget {
  const NavigationScreen({
    super.key,
    required this.title,
    required this.destination,
    this.origin,
  });

  final String title;
  final LatLng destination;

  /// Posizione dell'utente, se già nota (es. arrivando dal radar).
  final LatLng? origin;

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  late LatLng? _origin = widget.origin;
  bool _isDemoOrigin = false;
  TravelMode _mode = TravelMode.walk;
  bool _isLoading = false;
  List<AtmTrip> _trips = [];
  (AtmStop, double)? _nearest;

  Future<void> _selectMode(TravelMode mode) async {
    setState(() => _mode = mode);
    if (mode == TravelMode.atmBus) await _loadTrips();
  }

  Future<void> _loadTrips() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    final atm = context.read<AtmService>();
    var origin = _origin;
    if (origin == null || _isDemoOrigin) {
      final position = await LocationService().currentPosition(
        privacyConsent: context.read<SessionProvider>().sensorsAllowed,
      );
      _isDemoOrigin = position == null;
      origin = position ?? AppConstants.messinaCenter;
    }
    final nearest = await atm.findNearestStop(origin);
    final trips = await atm.planTrips(from: origin, to: widget.destination);
    if (!mounted) return;
    setState(() {
      _origin = origin;
      _nearest = nearest;
      _trips = trips;
      _isLoading = false;
    });
  }

  /// Apre il navigatore esterno: riceve solo la destinazione.
  Future<void> _openExternal() async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination':
          '${widget.destination.latitude},${widget.destination.longitude}',
      'travelmode': _mode == TravelMode.car ? 'driving' : 'walking',
    });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nessuna app disponibile per la navigazione.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final from = _origin;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            flex: 4,
            child: HubMap(
              // Con la posizione di partenza la mappa va reinquadrata.
              key: ValueKey(from),
              center: widget.destination,
              zoom: 16,
              fitTo: [widget.destination, ?from],
              polylines: [
                if (from != null)
                  Polyline(
                    points: [from, widget.destination],
                    color: AppColors.sea,
                    strokeWidth: 4,
                    pattern: StrokePattern.dashed(segments: const [10, 8]),
                  ),
              ],
              markers: [
                if (from != null)
                  Marker(
                    point: from,
                    width: 44,
                    height: 44,
                    child: const UserLocationDot(),
                  ),
                Marker(
                  point: widget.destination,
                  width: 40,
                  height: 40,
                  child: const MapDot(
                    icon: Icons.flag,
                    color: AppColors.messinaRed,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (mode, icon) in const [
                        (TravelMode.walk, Icons.directions_walk),
                        (TravelMode.car, Icons.directions_car),
                        (TravelMode.atmBus, Icons.directions_bus),
                      ])
                        ChoiceChip(
                          avatar: Icon(icon, size: 18),
                          label: Text(mode.label),
                          showCheckmark: false,
                          selected: _mode == mode,
                          onSelected: (_) => _selectMode(mode),
                        ),
                    ],
                  ),
                  if (from != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'In linea d’aria: '
                        '${formatDistance(distanceMeters(from, widget.destination))}'
                        '${_isDemoOrigin ? ' (da Piazza Duomo, posizione demo)' : ''}',
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_mode != TravelMode.atmBus)
                    FilledButton.icon(
                      onPressed: _openExternal,
                      icon: const Icon(Icons.directions),
                      label: const Text('Avvia navigazione'),
                    )
                  else
                    ..._buildAtm(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAtm() {
    if (_isLoading) return const [LinearProgressIndicator()];
    final nearest = _nearest;
    return [
      if (nearest != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.pin_drop, color: context.accent),
          title: Text('Fermata più vicina: ${nearest.$1.name}'),
          subtitle: Text(formatDistance(nearest.$2)),
          trailing: IconButton(
            tooltip: 'Aggiorna orari',
            onPressed: _loadTrips,
            icon: const Icon(Icons.refresh),
          ),
        ),
      if (_trips.isEmpty)
        const Text('Nessun collegamento diretto tra le linee incluse.'),
      for (final trip in _trips.take(6)) _TripCard(trip),
    ];
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard(this.trip);

  final AtmTrip trip;

  @override
  Widget build(BuildContext context) {
    final wait = trip.estimatedArrival.difference(DateTime.now()).inMinutes;
    final number = trip.line.type == AtmLineType.tram ? '28' : trip.line.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  LineMapScreen(line: trip.line, focus: trip.boardingStop),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppColors.seaGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        atmLineIcon(trip.line.type),
                        color: Colors.white,
                        size: 20,
                      ),
                      Text(
                        number,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip.line.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Passa alle ${formatTime(trip.estimatedArrival)} '
                        '(tra ${wait < 1 ? 'meno di 1' : wait} min) · '
                        '${trip.rideDuration.inMinutes} min di viaggio',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Sali a ${trip.boardingStop.name} '
                        '(${formatDistance(trip.walkingMeters)} a piedi), '
                        'scendi a ${trip.alightingStop.name} '
                        '(${formatDistance(trip.finalWalkingMeters)} alla meta)',
                        style: TextStyle(color: context.muted, fontSize: 13),
                      ),
                      if (trip.line.notice.isNotEmpty)
                        Text(
                          trip.line.notice,
                          style: TextStyle(fontSize: 12, color: context.alert),
                        ),
                      if (trip.isSimulated)
                        Text(
                          'Orari simulati',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
