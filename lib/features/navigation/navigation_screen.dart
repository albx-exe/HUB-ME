import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/geo_utils.dart';
import '../../widgets/hub_map.dart';

/// Mappa verso un luogo. La scelta del mezzo con ATM arriva nella fase 5.
class NavigationScreen extends StatelessWidget {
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

  /// Apre il navigatore esterno: riceve solo la destinazione.
  Future<void> _openExternal(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'walking',
    });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Nessuna app disponibile per la navigazione.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final from = origin;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: HubMap(
        center: destination,
        zoom: 16,
        fitTo: [destination, ?from],
        polylines: [
          if (from != null)
            Polyline(
              points: [from, destination],
              color: AppColors.sea,
              strokeWidth: 4,
              pattern: StrokePattern.dashed(segments: const [10, 8]),
            ),
        ],
        markers: [
          if (from != null)
            Marker(
              point: from,
              child: const Icon(Icons.my_location, color: AppColors.strait),
            ),
          Marker(
            point: destination,
            width: 48,
            height: 48,
            alignment: Alignment.topCenter,
            child: const Icon(Icons.location_on,
                size: 48, color: AppColors.messinaRed),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (from != null) ...[
                Text('In linea d’aria: '
                    '${formatDistance(distanceMeters(from, destination))}'),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openExternal(context),
                  icon: const Icon(Icons.directions),
                  label: const Text('Avvia navigazione'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
