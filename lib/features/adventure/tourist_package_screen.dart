import 'dart:math';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/territory.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/geo_utils.dart';
import '../../models/interest.dart';
import '../../models/itinerary.dart';
import '../../models/place.dart';
import '../../providers/adventure_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/location_service.dart';
import '../../widgets/hub_map.dart';

/// Crea un percorso con gli interessi scelti "al volo", senza toccare
/// quelli del profilo.
List<Place> buildTour({
  required List<Place> places,
  required Set<Interest> interests,
  required LatLng start,
  required int stops,
  double? maxKm,
}) {
  final candidates = places
      .where(
        (place) => Interest.matching(
          user: interests,
          topics: place.interests,
          text: '${place.name} ${place.overview}',
        ).isNotEmpty,
      )
      .where(
        (place) =>
            maxKm == null ||
            distanceMeters(start, place.position) <= maxKm * 1000,
      )
      .toList();
  // Ogni tappa è la più vicina alla precedente: meno strada, più visite.
  final tour = <Place>[];
  var here = start;
  while (tour.length < stops && candidates.isNotEmpty) {
    candidates.sort(
      (a, b) => distanceMeters(
        here,
        a.position,
      ).compareTo(distanceMeters(here, b.position)),
    );
    final next = candidates.removeAt(0);
    tour.add(next);
    here = next.position;
  }
  return tour;
}

/// Pacchetto Turista: interessi del momento, durata, percorso su mappa.
class TouristPackageScreen extends StatefulWidget {
  const TouristPackageScreen({super.key});

  @override
  State<TouristPackageScreen> createState() => _TouristPackageScreenState();
}

class _TouristPackageScreenState extends State<TouristPackageScreen> {
  static const _quick = [
    Interest.cultura,
    Interest.mare,
    Interest.natura,
    Interest.luoghiDiCulto,
    Interest.gastronomia,
    Interest.movida,
  ];
  static const _durations = [
    ('Un paio d’ore', 3),
    ('Mezza giornata', 5),
    ('Giornata', 8),
  ];

  final Set<Interest> _picked = {};
  int _stops = 5;
  bool _nearMe = true;
  LatLng? _start;
  bool _isUsingDemoStart = false;
  List<Place>? _tour;

  Future<void> _generate() async {
    final session = context.read<SessionProvider>();
    final places = context.read<CatalogProvider>().places;
    final position = await LocationService().currentPosition(
      privacyConsent: session.sensorsAllowed,
    );
    if (!mounted) return;
    final start = position ?? AppConstants.messinaCenter;
    setState(() {
      _start = start;
      _isUsingDemoStart = position == null;
      _tour = buildTour(
        places: places,
        interests: _picked,
        start: start,
        stops: _stops,
        maxKm: _nearMe ? 30 : null,
      );
    });
  }

  Future<void> _save(List<Place> tour) async {
    final user = context.read<SessionProvider>().user;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    try {
      await context.read<AdventureProvider>().save(
        Itinerary(
          id: const Uuid().v4(),
          ownerId: user.id,
          title: 'Pacchetto ${_picked.map((i) => i.label).join(', ')}',
          startDate: today,
          endDate: today,
          notificationId: Random().nextInt(1 << 30),
          stops: [
            for (final place in tour)
              ItineraryStop(
                type: StopType.place,
                refId: place.id,
                title: place.fullName,
                isSuggested: true,
              ),
          ],
        ),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Salvato in Avventura.')),
      );
      navigator.pop();
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tour = _tour;
    final start = _start;
    return Scaffold(
      appBar: AppBar(title: const Text('Pacchetto Turista')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Adesso voglio visitare luoghi di…',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final interest in _quick)
                FilterChip(
                  label: Text(interest.label),
                  selected: _picked.contains(interest),
                  onSelected: (value) => setState(
                    () => value
                        ? _picked.add(interest)
                        : _picked.remove(interest),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final (label, stops) in _durations)
                ButtonSegment(value: stops, label: Text(label)),
            ],
            selected: {_stops},
            onSelectionChanged: (value) => setState(() => _stops = value.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Solo vicino a me (30 km)'),
            subtitle: const Text('Spento: tutta la provincia'),
            value: _nearMe,
            onChanged: (value) => setState(() => _nearMe = value),
          ),
          FilledButton.icon(
            onPressed: _picked.isEmpty ? null : _generate,
            icon: const Icon(Icons.route),
            label: const Text('Crea il mio percorso'),
          ),
          if (tour != null && start != null) ...[
            const SizedBox(height: 20),
            if (tour.isEmpty)
              const Text(
                'Nessun luogo adatto qui: prova altri interessi o '
                'tutta la provincia.',
              )
            else ...[
              if (_isUsingDemoStart)
                Text(
                  'Posizione non disponibile: partenza da Piazza Duomo.',
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: 220,
                  child: HubMap(
                    key: ValueKey(tour),
                    center: start,
                    fitTo: [start, ...tour.map((place) => place.position)],
                    polylines: [
                      Polyline(
                        points: [start, ...tour.map((place) => place.position)],
                        color: AppColors.citrus,
                        strokeWidth: 4,
                      ),
                    ],
                    markers: [
                      Marker(
                        point: start,
                        width: 44,
                        height: 44,
                        child: const UserLocationDot(),
                      ),
                      for (final (index, place) in tour.indexed)
                        Marker(
                          point: place.position,
                          width: 30,
                          height: 30,
                          child: CircleAvatar(
                            backgroundColor: AppColors.citrus,
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              for (final (index, place) in tour.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconBubble(categoryIcon(place.category)),
                  title: Text('${index + 1}. ${place.name}'),
                  subtitle: Text(
                    '${place.municipality} · '
                    '${formatDistance(distanceMeters(index == 0 ? start : tour[index - 1].position, place.position))} '
                    'dalla tappa prima',
                  ),
                ),
              FilledButton.icon(
                onPressed: () => _save(tour),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Salva in Avventura'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
