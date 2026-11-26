import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/geo_utils.dart';
import '../../models/place.dart';
import '../../widgets/hub_map.dart';

/// Posizione scelta sulla mappa, con il nome da mostrare nel post.
class PickedLocation {
  const PickedLocation({required this.position, required this.name, this.place});

  final LatLng position;
  final String name;

  /// Luogo conosciuto a meno di 150 m: collega il post alla sua scheda.
  final Place? place;
}

/// Si sposta la mappa sotto il mirino, oppure si tocca un punto.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, required this.places, this.initial});

  final List<Place> places;
  final LatLng? initial;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _map = MapController();
  final _name = TextEditingController();
  late LatLng _point = widget.initial ?? AppConstants.messinaCenter;
  Place? _near;
  bool _nameEdited = false;

  @override
  void initState() {
    super.initState();
    _update(_point);
  }

  @override
  void dispose() {
    _map.dispose();
    _name.dispose();
    super.dispose();
  }

  void _update(LatLng point) {
    Place? near;
    var best = 150.0;
    for (final place in widget.places) {
      final distance = distanceMeters(point, place.position);
      if (distance < best) {
        best = distance;
        near = place;
      }
    }
    setState(() {
      _point = point;
      _near = near;
      if (!_nameEdited) _name.text = near?.fullName ?? '';
    });
  }

  void _confirm() {
    final typed = _name.text.trim();
    Navigator.pop(
      context,
      PickedLocation(
        position: _point,
        name: typed.isNotEmpty ? typed : 'Punto sulla mappa, Messina',
        place: typed == _near?.fullName ? _near : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scegli il punto')),
        body: Column(
          children: [
            Expanded(
              child: Listener(
                // A fine trascinamento il punto è il centro della mappa.
                onPointerUp: (_) => _update(_map.camera.center),
                child: HubMap(
                  controller: _map,
                  center: _point,
                  zoom: 16,
                  onTap: (point) {
                    _map.move(point, _map.camera.zoom);
                    _update(point);
                  },
                  markers: const [],
                  overlay: const IgnorePointer(
                    child: Center(
                      child: Padding(
                        // L'ago del segnaposto tocca il centro esatto.
                        padding: EdgeInsets.only(bottom: 44),
                        child: Icon(Icons.location_on,
                            size: 48, color: AppColors.messinaRed),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _name,
                      maxLength: 60,
                      onChanged: (_) => _nameEdited = true,
                      decoration: InputDecoration(
                        labelText: 'Nome del posto',
                        hintText: 'Es. Spiaggia di Mortelle',
                        counterText: '',
                        prefixIcon: Icon(Icons.edit_location_alt,
                            color: context.accent),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _confirm,
                        icon: const Icon(Icons.check),
                        label: const Text('Usa questo punto'),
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
