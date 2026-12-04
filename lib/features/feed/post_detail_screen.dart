import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/post.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../widgets/hub_image.dart';
import '../../widgets/media_carousel.dart';
import '../../widgets/rating_heart.dart';
import 'comments_sheet.dart';
import 'post_card.dart';

/// Post a tutto schermo: foto o video grande, testo intero e commenti.
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> with PostActions {
  Post? _post;

  @override
  Post get post => _post!;

  @override
  Widget build(BuildContext context) {
    _post = context.watch<FeedProvider>().postById(widget.postId);
    if (_post == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Questo post non c’è più.')),
      );
    }
    final userId = context.select<SessionProvider, String?>((s) => s.user?.id);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post'),
        actions: [
          if (post.authorId == userId ||
              context.select<SessionProvider, bool>((s) => s.isAdmin))
            IconButton(
              tooltip: 'Elimina post',
              onPressed: () async {
                final navigator = Navigator.of(context);
                if (await confirmDelete()) navigator.pop();
              },
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          PostHeader(post: post),
          if (post.hasMedia)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: MediaCarousel(
                    media: post.allMedia,
                    itemBuilder: (item) => item.isVideo
                        ? Center(child: PostVideo(source: item.ref))
                        : InteractiveViewer(
                            maxScale: 4,
                            child: HubImage(item.ref, fit: BoxFit.contain),
                          ),
                  ),
                ),
              ),
            ),
          if (post.imageCredit case final credit?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                credit,
                style: TextStyle(fontSize: 11, color: context.muted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Row(
              children: [
                RatingHeart(
                  average: post.averageRating,
                  count: post.ratings.length,
                  myRating: post.ratings[userId],
                  onRate: rate,
                ),
                const Spacer(),
                if (post.canNavigate)
                  TextButton.icon(
                    onPressed: openNavigation,
                    icon: const Icon(Icons.public),
                    label: const Text('Portami qui'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PostText(post: post),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'Commenti (${post.comments.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: () => showCommentsSheet(context, post.id),
                  icon: const Icon(Icons.add_comment_outlined),
                  label: const Text('Commenta'),
                ),
              ],
            ),
          ),
          for (final comment in post.comments)
            ListTile(
              title: Text(
                comment.authorName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(comment.text),
              trailing: Text(
                formatAge(comment.createdAt, DateTime.now()),
                style: TextStyle(color: context.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Lettore video con play/pausa e barra di avanzamento.
class PostVideo extends StatefulWidget {
  const PostVideo({super.key, required this.source});

  /// URL https oppure file sul telefono.
  final String source;

  @override
  State<PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final source = widget.source;
    final controller = source.startsWith('/')
        ? VideoPlayerController.file(File(source))
        : VideoPlayerController.networkUrl(Uri.parse(source));
    _controller = controller;
    controller.initialize().then(
      (_) {
        if (!mounted) return;
        controller.setLooping(true);
        setState(() {});
      },
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null) {
      return const AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: Color(0xFF0B1220),
          child: Center(
            child: Text(
              'Video non disponibile',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      );
    }
    if (!controller.value.isInitialized) {
      return const AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: Color(0xFF0B1220),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: controller.value.aspectRatio,
      child: GestureDetector(
        onTap: () => setState(
          () => controller.value.isPlaying
              ? controller.pause()
              : controller.play(),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(controller),
            if (!controller.value.isPlaying)
              const CircleAvatar(
                radius: 32,
                backgroundColor: Colors.black54,
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 42,
                  color: Colors.white,
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: VideoProgressIndicator(controller, allowScrubbing: true),
            ),
          ],
        ),
      ),
    );
  }
}
