import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import 'hub_image.dart';

/// Mappa OpenStreetMap con attribuzione, usata in tutta l'app.
class HubMap extends StatelessWidget {
  const HubMap({
    super.key,
    required this.center,
    required this.markers,
    this.polylines = const [],
    this.zoom = 15,
    this.controller,
    this.onReady,
    this.fitTo = const [],
  });

  final LatLng center;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final double zoom;
  final MapController? controller;
  final VoidCallback? onReady;

  /// Punti da inquadrare all'apertura; con meno di due si usa [center].
  final List<LatLng> fitTo;

  @override
  Widget build(BuildContext context) => FlutterMap(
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
        ),
        children: [
          if (HubImage.networkEnabled)
            TileLayer(
              urlTemplate: AppConstants.osmTileUrl,
              userAgentPackageName: AppConstants.packageName,
              maxNativeZoom: 19,
              tileBuilder: context.isDark ? darkModeTileBuilder : null,
            ),
          if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
          MarkerLayer(markers: markers),
          Align(
            alignment: Alignment.bottomRight,
            child: GestureDetector(
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
                mode: LaunchMode.externalApplication,
              ),
              child: Container(
                color: Colors.white70,
                padding: const EdgeInsets.all(3),
                child: const Text(AppConstants.osmAttribution,
                    style: TextStyle(fontSize: 11, color: AppColors.ink)),
              ),
            ),
          ),
        ],
      );
}
