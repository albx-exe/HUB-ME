import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Elementi grafici condivisi: intestazioni a onda, badge, scheletri di
/// caricamento, stati vuoti illustrati e divisori.
///
/// Tutti controllano `context.decorative`: in modalità ipovedenti tolgono
/// gradienti, onde e ombre e usano colori pieni ad alto contrasto.

/// Bordo inferiore a onda, come il profilo dello Stretto.
class WaveClipper extends CustomClipper<Path> {
  const WaveClipper({this.depth = 28});

  final double depth;

  @override
  Path getClip(Size size) {
    final h = size.height;
    final w = size.width;
    return Path()
      ..lineTo(0, h - depth)
      ..quadraticBezierTo(w * 0.22, h, w * 0.5, h - depth * 0.55)
      ..quadraticBezierTo(w * 0.8, h - depth * 1.25, w, h - depth * 0.35)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(WaveClipper oldClipper) => oldClipper.depth != depth;
}

/// Intestazione con gradiente marino e bordo a onda. In modalità ipovedenti
/// diventa un riquadro nero con un bordo netto.
class CurvedHeader extends StatelessWidget {
  const CurvedHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 14, 16, 40),
    this.gradient = AppColors.seaGradient,
  });

  final Widget child;
  final EdgeInsets padding;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    if (!context.decorative) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(bottom: BorderSide(color: context.ink, width: 2)),
        ),
        child: Padding(padding: padding.copyWith(bottom: 14), child: child),
      );
    }
    return ClipPath(
      clipper: const WaveClipper(),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: Stack(
          children: [
            // Cerchi di luce, come riflessi sull'acqua.
            const Positioned(
              right: -40,
              top: -50,
              child: _Glow(size: 170, alpha: 0.12),
            ),
            const Positioned(
              left: -30,
              bottom: -60,
              child: _Glow(size: 140, alpha: 0.08),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    ),
  );
}

/// Badge a pillola con icona: categorie, relazioni, premi.
class HubPill extends StatelessWidget {
  const HubPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.onPhoto = false,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color? color;

  /// Sopra una foto: fondo scuro semitrasparente e testo bianco.
  final bool onPhoto;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final tint = color ?? context.accent;
    final Color background;
    final Color foreground;
    final Color border;
    if (!decorative) {
      background = Colors.black;
      foreground = Colors.white;
      border = Theme.of(context).colorScheme.primary;
    } else if (onPhoto) {
      background = Colors.black.withValues(alpha: 0.55);
      foreground = Colors.white;
      border = Colors.white24;
    } else {
      background = tint.withValues(alpha: 0.14);
      foreground = tint;
      border = tint.withValues(alpha: 0.35);
    }
    final size = dense ? 11.0 : 12.5;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 10,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: border, width: decorative ? 1 : 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: size + 3,
              color: onPhoto && decorative && color != null
                  ? color
                  : foreground,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: size,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Velo scuro in basso sulle foto per leggere il testo bianco.
class PhotoScrim extends StatelessWidget {
  const PhotoScrim({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: context.decorative
        ? const BoxDecoration(gradient: AppColors.photoScrim)
        // Alto contrasto: fascia quasi nera, senza sfumature.
        : const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.4, 0.4],
              colors: [Colors.transparent, Color(0xF0000000)],
            ),
          ),
  );
}

/// Riflesso che scorre sugli scheletri di caricamento. Fermo in modalità
/// ipovedenti (e quando il telefono chiede meno animazioni).
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        !context.decorative || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.outline;
    final light = context.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.75);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) {
          final dx = bounds.width * (2.5 * _controller.value - 1.25);
          return LinearGradient(
            colors: [base, Color.alphaBlend(light, base), base],
            stops: const [0.35, 0.5, 0.65],
            transform: _Slide(dx),
          ).createShader(bounds);
        },
        child: child,
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.dx);
  final double dx;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(dx, 0, 0);
}

/// Rettangolo grigio al posto di testo o foto in arrivo.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 10,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.outline,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Scheletro di un post del feed durante il caricamento.
class PostSkeleton extends StatelessWidget {
  const PostSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Caricamento',
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  SkeletonBox(width: 40, height: 40, radius: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 120),
                        SizedBox(height: 6),
                        SkeletonBox(width: 80, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const AspectRatio(
                aspectRatio: 1.25,
                child: SkeletonBox(radius: 20),
              ),
              const SizedBox(height: 14),
              const SkeletonBox(),
              const SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: 0.6,
                child: const SkeletonBox(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Illustrazione composta per gli stati vuoti: un'icona grande dentro
/// cerchi concentrici, con piccole icone che le girano intorno.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.satellites = const [Icons.waves, Icons.wb_sunny_outlined],
    this.action,
    this.compact = false,
  });

  /// Illustrazione più piccola, per gli spazi ridotti.
  final bool compact;

  final IconData icon;
  final String title;
  final String? message;
  final List<IconData> satellites;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final accent = context.accent;
    final scale = compact ? 0.66 : 1.0;
    final content = Padding(
      padding: EdgeInsets.all(compact ? 12 : 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Transform.scale(
              scale: scale,
              child: SizedBox.square(
                dimension: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final (size, alpha) in const [
                      (150.0, 0.07),
                      (112.0, 0.12),
                    ])
                      Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: decorative
                              ? accent.withValues(alpha: alpha)
                              : null,
                          border: decorative
                              ? null
                              : Border.all(color: accent, width: 2),
                        ),
                      ),
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: decorative ? AppColors.seaGradient : null,
                        color: decorative ? null : Colors.black,
                        border: decorative
                            ? null
                            : Border.all(color: accent, width: 3),
                      ),
                      child: Icon(
                        icon,
                        size: 38,
                        color: decorative ? Colors.white : accent,
                      ),
                    ),
                    for (final (index, satellite) in satellites.indexed)
                      Transform.translate(
                        offset: Offset.fromDirection(
                          -math.pi / 4 + index * math.pi * 0.85,
                          62,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: decorative
                                ? (index.isEven
                                      ? AppColors.lavender
                                      : AppColors.cyan)
                                : Colors.black,
                            border: decorative
                                ? null
                                : Border.all(color: accent, width: 2),
                          ),
                          child: Icon(
                            satellite,
                            size: 18,
                            color: decorative ? Colors.white : accent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 0 : 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
    // Dentro una lista l'altezza è libera; altrove si scorre se serve.
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: constraints.hasBoundedHeight
            ? SingleChildScrollView(child: content)
            : content,
      ),
    );
  }
}

/// Titolo di sezione con icona e una piccola onda decorativa: separa le
/// parti della Home.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.color,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final String? subtitle;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.accent;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        child: Row(
          children: [
            IconBubble(icon, color: tint, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12.5, color: context.muted),
                    ),
                  const SizedBox(height: 4),
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 64,
                      height: 8,
                      child: CustomPaint(
                        painter: _WaveLinePainter(
                          context.decorative ? tint : context.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _WaveLinePainter extends CustomPainter {
  const _WaveLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(0, size.height / 2);
    const waves = 3;
    final step = size.width / waves;
    for (var i = 0; i < waves; i++) {
      final x = i * step;
      path.quadraticBezierTo(
        x + step / 4,
        i.isEven ? 0 : size.height,
        x + step / 2,
        size.height / 2,
      );
      path.quadraticBezierTo(
        x + step * 3 / 4,
        i.isEven ? size.height : 0,
        x + step,
        size.height / 2,
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WaveLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Filtro a pillola che cambia colore e larghezza con un'animazione.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final scheme = Theme.of(context).colorScheme;
    final Color background = selected
        ? (decorative ? AppColors.strait : scheme.primary)
        : context.card;
    final Color foreground = selected
        ? (decorative ? Colors.white : scheme.onPrimary)
        : context.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 16 : 12,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(40),
            border: Border.all(
              color: selected && decorative
                  ? Colors.transparent
                  : context.outline,
              width: decorative ? 1 : 2,
            ),
            boxShadow: selected && decorative
                ? [
                    BoxShadow(
                      color: AppColors.strait.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: foreground),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ombra morbida delle card con foto; nessuna in modalità ipovedenti.
List<BoxShadow>? softShadow(BuildContext context) => context.decorative
    ? [
        BoxShadow(
          color: Colors.black.withValues(alpha: context.isDark ? 0.45 : 0.14),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ]
    : null;
