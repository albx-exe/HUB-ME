import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Cuore riempito di rosso in proporzione alla media: mezzo cuore = 2,5 su 5.
class FilledHeart extends StatelessWidget {
  const FilledHeart({super.key, required this.fraction, this.size = 28});

  /// Da 0 (vuoto) a 1 (pieno).
  final double fraction;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Icon(Icons.favorite, size: size, color: context.outline),
            // Il rosso sale dal basso come un liquido.
            ClipRect(
              clipper: _FromBottom(fraction.clamp(0.0, 1.0)),
              child: Icon(Icons.favorite, size: size, color: AppColors.heart),
            ),
            Icon(Icons.favorite_border,
                size: size,
                color: fraction > 0 ? AppColors.heart : context.muted),
          ],
        ),
      );
}

class _FromBottom extends CustomClipper<Rect> {
  _FromBottom(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
      0, size.height * (1 - fraction), size.width, size.height);

  @override
  bool shouldReclip(_FromBottom oldClipper) => oldClipper.fraction != fraction;
}

/// Gradimento da 1 a 5: tieni premuto sul cuore e scorri a destra o a
/// sinistra, poi lascia. Un tocco spiega il gesto; tenendo premuto senza
/// scorrere si conferma il valore mostrato.
class RatingHeart extends StatefulWidget {
  const RatingHeart({
    super.key,
    required this.average,
    required this.count,
    required this.myRating,
    required this.onRate,
  });

  final double? average;
  final int count;
  final int? myRating;
  final ValueChanged<int> onRate;

  @override
  State<RatingHeart> createState() => _RatingHeartState();
}

class _RatingHeartState extends State<RatingHeart> {
  /// Pixel di scorrimento per passare al valore successivo.
  static const _step = 28.0;

  OverlayEntry? _bubble;
  int _value = 3;
  int _startValue = 3;

  @override
  void dispose() {
    _bubble?.remove();
    super.dispose();
  }

  void _start(LongPressStartDetails details) {
    _startValue = widget.myRating ?? 3;
    _value = _startValue;
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    _bubble = OverlayEntry(
      builder: (_) => Positioned(
        left: (origin.dx - 70).clamp(8.0, double.infinity),
        top: origin.dy - 72,
        child: _Bubble(value: _value),
      ),
    );
    Overlay.of(context).insert(_bubble!);
  }

  void _move(LongPressMoveUpdateDetails details) {
    final next =
        (_startValue + (details.offsetFromOrigin.dx / _step).round()).clamp(1, 5);
    if (next == _value) return;
    _value = next;
    _bubble?.markNeedsBuild();
  }

  void _end(LongPressEndDetails details) {
    _bubble?.remove();
    _bubble = null;
    widget.onRate(_value);
  }

  void _explain() => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tieni premuto sul cuore e scorri: a destra aumenti, '
              'a sinistra diminuisci il voto da 1 a 5.'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final average = widget.average;
    final mine = widget.myRating;
    return Semantics(
      button: true,
      label: average == null
          ? 'Gradimento: nessun voto. Tieni premuto e scorri per votare'
          : 'Gradimento ${average.toStringAsFixed(1)} su 5 da '
              '${widget.count} voti',
      child: GestureDetector(
        onTap: _explain,
        onLongPressStart: _start,
        onLongPressMoveUpdate: _move,
        onLongPressEnd: _end,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledHeart(fraction: (average ?? 0) / 5),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  average == null
                      ? 'Vota'
                      : '${average.toStringAsFixed(1).replaceAll('.', ',')}'
                          ' (${widget.count})'
                          '${mine == null ? '' : ' · tu $mine'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fumetto con il voto che si sta scegliendo.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.nightCardHigh,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.heart.withValues(alpha: 0.5)),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= 5; i++)
                AnimatedScale(
                  scale: i == value ? 1.3 : 1,
                  duration: const Duration(milliseconds: 120),
                  child: Icon(
                    i <= value ? Icons.favorite : Icons.favorite_border,
                    color: AppColors.heart,
                    size: 24,
                  ),
                ),
              const SizedBox(width: 8),
              Text('$value/5',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      );
}
