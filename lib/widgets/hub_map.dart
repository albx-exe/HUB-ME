import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import 'hub_image.dart';

/// Mappa minimale: tessere OpenStreetMap (gratuite, senza chiave) rese in
/// scala di grigi tenui, chiare o scure secondo il tema.
class HubMap extends StatelessWidget {
  const HubMap({
    super.key,
    required this.center,
    required this.markers,
    this.polylines = const [],
    this.zoom = 15,
    this.controller,
    this.onReady,
    this.onTap,
    this.fitTo = const [],
    this.overlay,
  });

  final LatLng center;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final double zoom;
  final MapController? controller;
  final VoidCallback? onReady;
  final void Function(LatLng point)? onTap;

  /// Punti da inquadrare all'apertura; con meno di due si usa [center].
  final List<LatLng> fitTo;

  /// Livello extra sopra i segnaposto (es. il mirino del selettore).
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final filter = ColorFilter.matrix(context.isDark ? _night : _day);
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        initialCameraFit: fitTo.length < 2
            ? null
            : CameraFit.coordinates(
                coordinates: fitTo,
                padding: const EdgeInsets.all(56),
                maxZoom: 17,
              ),
        minZoom: 8,
        maxZoom: 19,
        onMapReady: onReady,
        onTap: onTap == null ? null : (_, point) => onTap!(point),
      ),
      children: [
        if (HubImage.networkEnabled)
          TileLayer(
            urlTemplate: AppConstants.osmTileUrl,
            tileBuilder: (_, tile, _) =>
                ColorFiltered(colorFilter: filter, child: tile),
            userAgentPackageName: AppConstants.packageName,
            maxNativeZoom: 19,
          ),
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        MarkerLayer(markers: markers),
        ?overlay,
        Align(
          alignment: Alignment.bottomRight,
          child: GestureDetector(
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: context.card.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(AppConstants.osmAttribution,
                  style: TextStyle(fontSize: 10, color: context.muted)),
            ),
          ),
        ),
      ],
    );
  }
}

// Grigio chiaro poco contrastato (giorno) e grigio scuro invertito (notte).
const _day = <double>[
  0.17, 0.41, 0.07, 0, 70, //
  0.17, 0.41, 0.07, 0, 72,
  0.17, 0.41, 0.07, 0, 78,
  0, 0, 0, 1, 0,
];
const _night = <double>[
  -0.14, -0.33, -0.06, 0, 150, //
  -0.14, -0.33, -0.06, 0, 152,
  -0.14, -0.33, -0.06, 0, 162,
  0, 0, 0, 1, 0,
];

/// Segnaposto rotondo e pulito, con bordo e ombra leggera.
class MapDot extends StatelessWidget {
  const MapDot({super.key, required this.icon, required this.color, this.size = 36});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [
            BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: Icon(icon, size: size * 0.5, color: Colors.white),
      );
}

/// Posizione dell'utente: punto blu con un alone che pulsa.
class UserLocationDot extends StatelessWidget {
  const UserLocationDot({super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.4, end: 1),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOut,
        builder: (_, value, child) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 44 * value,
              height: 44 * value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.sea.withValues(alpha: 0.35 * (1.2 - value)),
              ),
            ),
            child!,
          ],
        ),
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.sea,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
        ),
      );
}
