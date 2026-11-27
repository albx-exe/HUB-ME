import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/atm.dart';
import '../../services/atm_service.dart';
import '../../widgets/hub_map.dart';

IconData atmLineIcon(AtmLineType type) =>
    type == AtmLineType.tram ? Icons.tram : Icons.directions_bus;

/// Mappa di una linea ATM con i mezzi in movimento.
class LineMapScreen extends StatefulWidget {
  const LineMapScreen({super.key, required this.line, this.focus});

  final AtmLine line;

  /// Fermata di salita, evidenziata.
  final AtmStop? focus;

  @override
  State<LineMapScreen> createState() => _LineMapScreenState();
}

class _LineMapScreenState extends State<LineMapScreen> {
  late final Stream<List<AtmVehicle>> _vehicles;
  late final Future<List<AtmStop>> _stops;

  @override
  void initState() {
    super.initState();
    final atm = context.read<AtmService>();
    _vehicles = atm.watchVehicles(widget.line.id);
    _stops = atm.getStops();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    return Scaffold(
      appBar: AppBar(title: Text(line.name)),
      body: FutureBuilder(
        future: _stops,
        builder: (context, stopsSnapshot) {
          final stops = (stopsSnapshot.data ?? const <AtmStop>[]).where(
            (stop) => line.stopIds.contains(stop.id),
          );
          return StreamBuilder(
            stream: _vehicles,
            builder: (context, snapshot) {
              final vehicles = snapshot.data ?? const <AtmVehicle>[];
              return Column(
                children: [
                  Expanded(
                    child: HubMap(
                      center: widget.focus?.position ?? line.path.first,
                      fitTo: widget.focus == null ? line.path : const [],
                      polylines: [
                        Polyline(
                          points: line.path,
                          color: AppColors.sea,
                          strokeWidth: 5,
                          borderColor: Colors.black26,
                          borderStrokeWidth: 2,
                        ),
                      ],
                      markers: [
                        for (final stop in stops)
                          Marker(
                            point: stop.position,
                            width: 18,
                            height: 18,
                            child: Tooltip(
                              message: stop.name,
                              triggerMode: TooltipTriggerMode.tap,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: stop.id == widget.focus?.id
                                      ? AppColors.messinaRed
                                      : Colors.white,
                                  border: Border.all(
                                    color: AppColors.strait,
                                    width: 3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final vehicle in vehicles)
                          Marker(
                            key: ValueKey(vehicle.id),
                            point: vehicle.position,
                            width: 40,
                            height: 40,
                            child: MapDot(
                              icon: atmLineIcon(line.type),
                              color: AppColors.citrus,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Text(
                            vehicles.any((vehicle) => vehicle.isSimulated)
                                ? '${vehicles.length} mezzi · posizioni '
                                      'simulate, aggiornate ogni secondo'
                                : '${vehicles.length} mezzi in servizio',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (line.notice.isNotEmpty)
                            Text(
                              line.notice,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.messinaRed,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
