import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Simbolo di Hub-ME: una bussola con ago sfaccettato. All'apertura l'ago
/// oscilla e si ferma, come una bussola vera.
class HubLogo extends StatelessWidget {
  const HubLogo({super.key, this.size = 112});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: -2.4, end: 0),
          duration: const Duration(milliseconds: 1600),
          curve: Curves.elasticOut,
          builder: (_, angle, _) => CustomPaint(
            size: Size.square(size),
            painter: _CompassPainter(angle),
          ),
        ),
      );
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.angle);

  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape =
        RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.26));
    // L'ombra in basso dà spessore al riquadro.
    canvas.drawRRect(shape.shift(Offset(0, size.width * 0.05)),
        Paint()..color = const Color(0xFF001D36));
    canvas.drawRRect(
        shape, Paint()..shader = AppColors.seaGradient.createShader(rect));

    final unit = size.width / 74;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(
      Offset.zero,
      27 * unit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * unit
        ..color = Colors.white,
    );
    canvas.rotate(angle);
    void facet(Color color, double x, double y, double side) =>
        canvas.drawPath(
          Path()
            ..moveTo(x * unit, y * unit)
            ..lineTo(6.4 * side * unit, 3.1 * side * unit)
            ..lineTo(0, 0)
            ..close(),
          Paint()..color = color,
        );
    facet(AppColors.citrus, 13, -16, -1);
    facet(const Color(0xFFD97F36), 13, -16, 1);
    facet(Colors.white, -13, 16, -1);
    facet(const Color(0xFFC3D6E6), -13, 16, 1);
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

/// Titolo con un leggero rilievo; le lettere salgono una dopo l'altra.
class HubTitle extends StatelessWidget {
  const HubTitle(this.text, {super.key, this.fontSize = 54});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final letters = text.split('');
    return Semantics(
      label: text,
      header: true,
      child: ExcludeSemantics(
        child: FittedBox(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            builder: (_, value, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, letter) in letters.indexed)
                  _letter(letter, index, _progress(value, index, letters.length)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _progress(double value, int index, int count) =>
      Curves.easeOutBack.transform(
          ((value * 1.6 - index / count * 0.6).clamp(0.0, 1.0)));

  Widget _letter(String letter, int index, double progress) =>
      Transform.translate(
        offset: Offset(0, (1 - progress) * 28),
        child: Opacity(
          opacity: math.min(1, math.max(0, progress)),
          child: Text(
            letter,
            style: TextStyle(
              fontFamily: 'Sora',
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              // "ME" in oro: Messina.
              color: index >= 4 ? AppColors.citrus : Colors.white,
              shadows: const [
                Shadow(color: Color(0xFF00365F), offset: Offset(0, 2)),
                Shadow(color: Color(0xFF002440), offset: Offset(0, 4)),
              ],
            ),
          ),
        ),
      );
}

/// Sfondo scuro con una griglia sottile, per le schermate iniziali.
class NightBackdrop extends StatelessWidget {
  const NightBackdrop({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.6),
            radius: 1.2,
            colors: [Color(0xFF0B4474), AppColors.nightBackground],
          ),
        ),
        child: CustomPaint(
          painter: _GridPainter(),
          child: SizedBox.expand(child: child),
        ),
      );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = const Color(0x0DFFFFFF);
    for (var x = 0.0; x < size.width; x += 36) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y < size.height; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}