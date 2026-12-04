import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../services/media_service.dart';

/// Foto da URL https o asset; in mancanza, una "cartolina" colorata.
class HubImage extends StatelessWidget {
  const HubImage(
    this.imageRef, {
    super.key,
    this.fit = BoxFit.cover,
    this.isVideo = false,
  });

  final String? imageRef;
  final BoxFit fit;

  /// Per i video si mostra l'anteprima con il simbolo play.
  final bool isVideo;

  /// Nei test non si scaricano immagini.
  static bool networkEnabled = true;

  static const cards = {
    'card:mare': AppColors.seaGradient,
    'card:agrumi': LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.violet, AppColors.messinaRed],
    ),
    'card:tramonto': LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.strait, AppColors.violet],
    ),
  };

  @override
  Widget build(BuildContext context) {
    if (!isVideo) return _image(imageRef ?? '');
    final thumbnail = MediaService.videoThumbnail(imageRef ?? '');
    return Stack(
      fit: StackFit.expand,
      children: [
        if (thumbnail != null)
          _image(thumbnail)
        else
          const ColoredBox(color: Color(0xFF0B1220)),
        const Center(
          child: CircleAvatar(
            radius: 30,
            backgroundColor: Colors.black54,
            child: Icon(
              Icons.play_arrow_rounded,
              size: 40,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _image(String ref) {
    // File sul telefono (contenuti della modalità Demo).
    if (ref.startsWith('/')) {
      return Image.file(
        File(ref),
        fit: fit,
        cacheWidth: 1080,
        errorBuilder: (_, _, _) => const _Card(gradient: AppColors.seaGradient),
      );
    }
    if (ref.startsWith('https://') && networkEnabled) {
      return CachedNetworkImage(
        imageUrl: ref,
        // Wikimedia chiede alle app di identificarsi.
        httpHeaders: const {'User-Agent': 'HubME/1.0 (prototipo Android)'},
        fit: fit,
        memCacheWidth: 1080,
        placeholder: (context, _) => ColoredBox(color: context.outline),
        errorWidget: (_, _, _) => const _Card(gradient: AppColors.seaGradient),
      );
    }
    if (ref.startsWith('assets/')) {
      return Image.asset(
        ref,
        fit: fit,
        errorBuilder: (_, _, _) => const _Card(gradient: AppColors.seaGradient),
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
