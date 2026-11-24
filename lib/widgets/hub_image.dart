import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Foto da URL https o asset; in mancanza, una "cartolina" colorata.
class HubImage extends StatelessWidget {
  const HubImage(this.imageRef, {super.key, this.fit = BoxFit.cover});

  final String? imageRef;
  final BoxFit fit;

  /// Nei test non si scaricano immagini.
  static bool networkEnabled = true;

  static const cards = {
    'card:mare': AppColors.seaGradient,
    'card:agrumi': LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.citrus, AppColors.messinaRed],
    ),
    'card:tramonto': LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.strait, AppColors.citrus],
    ),
  };

  @override
  Widget build(BuildContext context) {
    final ref = imageRef ?? '';
    if (ref.startsWith('https://') && networkEnabled) {
      return CachedNetworkImage(
        imageUrl: ref,
        // Wikimedia chiede alle app di identificarsi.
        httpHeaders: const {'User-Agent': 'HubME/1.0 (prototipo Android)'},
        fit: fit,
        memCacheWidth: 1080,
        placeholder: (_, _) => const ColoredBox(color: AppColors.outline),
        errorWidget: (_, _, _) => const _Card(gradient: AppColors.seaGradient),
      );
    }
    if (ref.startsWith('assets/')) {
      return Image.asset(
        ref,
        fit: fit,
        errorBuilder: (_, _, _) =>
            const _Card(gradient: AppColors.seaGradient),
      );
    }
    return _Card(gradient: cards[ref] ?? AppColors.seaGradient);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.gradient});

  final Gradient gradient;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: const Center(
          child: Icon(Icons.explore, size: 48, color: Colors.white70),
        ),
      );
}
