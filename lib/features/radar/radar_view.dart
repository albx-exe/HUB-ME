import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/radar.dart';

const radarIcons = {
  RadarTargetType.place: Icons.place,
  RadarTargetType.event: Icons.event,
  RadarTargetType.atmStop: Icons.directions_bus,
};

const radarColors = {
  RadarTargetType.place: AppColors.sea,
  RadarTargetType.event: AppColors.citrus,
  RadarTargetType.atmStop: Color(0xFF7BD389),
};

/// Vista "Radar/Mirino": in alto i luoghi davanti al telefono, in basso il
/// radar circolare con tutto ciò che sta attorno.
class RadarSightView extends StatelessWidget {
  const RadarSightView({
    super.key,
    required this.state,
    required this.rangeMeters,
    required this.onTap,
  });

  final RadarState state;
  final double rangeMeters;
  final ValueChanged<RadarReading> onTap;

  /// Ampiezza del mirino: 35° a sinistra e 35° a destra.
  static const _halfField = 35.0;
  static const _maxLabels = 6;

  @override
  Widget build(BuildContext context) {
    final heading = state.heading ?? 0;
    final visible = state.readings
        .where((reading) => reading.relativeAngle.abs() <= _halfField)
        .take(_maxLabels)
        .toList();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF001D36), AppColors.strait],
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 60),
          Text(
            '${heading.round() % 360}° ${cardinal(heading)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          Expanded(
            flex: 6,
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  const Center(
                    child: VerticalDivider(color: Colors.white24, width: 2),
                  ),
                  if (visible.isEmpty)
                    const Center(
                      child: Text(
                        'Niente in questa direzione.\nGira su te stesso.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  for (final (index, reading) in visible.indexed)
                    _positioned(box, index, visible.length, reading),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: CustomPaint(
                size: Size.infinite,
                painter: _RadarPainter(state.readings, heading, rangeMeters),
              ),
            ),
          ),
          const SizedBox(height: 44),
        ],
      ),
    );
  }

  /// In orizzontale la direzione, in verticale la distanza (vicino = in basso).
  Widget _positioned(
    BoxConstraints box,
    int index,
    int count,
    RadarReading reading,
  ) {
    final width = math.min(190.0, box.maxWidth * 0.5);
    final x = (reading.relativeAngle / _halfField + 1) / 2;
    final rowHeight = box.maxHeight / math.max(count, 1);
    return Positioned(
      key: ValueKey('${reading.target.type.name}-${reading.target.id}'),
      left: x * (box.maxWidth - width),
      top: rowHeight * (count - 1 - index),
      width: width,
      height: math.min(rowHeight, 56),
      child: _TargetLabel(reading: reading, onTap: () => onTap(reading)),
    );
  }
}

class _TargetLabel extends StatelessWidget {
  const _TargetLabel({required this.reading, required this.onTap});

  final RadarReading reading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isAimed = reading.relativeAngle.abs() < 8;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isAimed ? Colors.white : Colors.white24,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(
                  radarIcons[reading.target.type],
                  size: 20,
                  color: radarColors[reading.target.type],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${reading.target.title} · '
                    '${formatDistance(reading.distanceMeters)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: isAimed ? AppColors.ink : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.readings, this.heading, this.rangeMeters);

  final List<RadarReading> readings;
  final double heading;
  final double rangeMeters;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 10;
    if (radius <= 0) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white30;
    for (var ring = 1; ring <= 3; ring++) {
      canvas.drawCircle(center, radius * ring / 3, line);
    }
    // Settore inquadrato dal telefono (verso l'alto).
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      _radians(-90 - RadarSightView._halfField),
      _radians(RadarSightView._halfField * 2),
      true,
      Paint()..color = AppColors.sea.withValues(alpha: 0.25),
    );
    // Nord, che ruota insieme alla bussola.
    final north = _point(center, radius, -heading);
    final text = TextPainter(
      text: const TextSpan(
        text: 'N',
        style: TextStyle(color: AppColors.citrus, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, north - Offset(text.width / 2, text.height / 2));

    for (final reading in readings) {
      // La radice quadrata distanzia meglio i luoghi vicini.
      final ratio = math.sqrt(
        (reading.distanceMeters / rangeMeters).clamp(0.0, 1.0),
      );
      canvas.drawCircle(
        _point(center, radius * ratio, reading.relativeAngle),
        4.5,
        Paint()..color = radarColors[reading.target.type] ?? Colors.white,
      );
    }
    canvas.drawCircle(center, 5, Paint()..color = Colors.white);
  }

  static double _radians(double degrees) => degrees * math.pi / 180;

  static Offset _point(Offset center, double distance, double angle) =>
      center +
      Offset(math.sin(_radians(angle)), -math.cos(_radians(angle))) * distance;

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.readings != readings || oldDelegate.heading != heading;
}
