import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/post.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../widgets/hub_image.dart';
import '../navigation/navigation_screen.dart';
import 'comments_sheet.dart';

/// Post in stile social: foto grande, azioni, descrizione e hashtag.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post});

  final Post post;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _showHeart = false;
  bool _isSaving = false;

  Post get post => widget.post;

  Future<void> _toggleLike() async {
    final user = context.read<SessionProvider>().user;
    if (user == null || _isSaving) return;
    final messenger = ScaffoldMessenger.of(context);
    _isSaving = true;
    try {
      await context.read<FeedProvider>().toggleLike(post, user);
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      _isSaving = false;
    }
  }

  /// Il doppio tocco aggiunge il "mi piace", non lo toglie mai.
  void _doubleTap() {
    final user = context.read<SessionProvider>().user;
    if (user != null && !post.likedBy.contains(user.id)) _toggleLike();
    setState(() => _showHeart = true);
  }

  void _openNavigation() {
    final position = post.position;
    if (position == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NavigationScreen(
          title: post.placeName ?? 'Luogo del post',
          destination: position,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.select<SessionProvider, String?>((s) => s.user?.id);
    final isLiked = post.likedBy.contains(userId);
    final placeName = post.placeName;
    final credit = post.imageCredit;
    final photo = post.authorPhotoUrl;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.sea,
              foregroundImage: photo == null || !HubImage.networkEnabled
                  ? null
                  : NetworkImage(photo),
              onForegroundImageError:
                  photo == null || !HubImage.networkEnabled
                      ? null
                      : (_, _) {},
              child: Text(
                post.authorName.characters.lastOrNull ?? '?',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            title: Text(
              post.authorName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: placeName == null
                ? null
                : Text(placeName, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Text(
              formatAge(post.createdAt, DateTime.now()),
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          GestureDetector(
            onDoubleTap: _doubleTap,
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  HubImage(post.imageRef),
                  if (credit != null)
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        color: Colors.black54,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        child: Text(
                          credit,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  if (_showHeart)
                    Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.elasticOut,
                        onEnd: () {
                          if (mounted) setState(() => _showHeart = false);
                        },
                        builder: (_, value, child) =>
                            Transform.scale(scale: value, child: child),
                        child: const Icon(Icons.favorite,
                            size: 110, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: isLiked ? 'Togli mi piace' : 'Mi piace',
                onPressed: _toggleLike,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    key: ValueKey(isLiked),
                    color: isLiked ? AppColors.messinaRed : AppColors.ink,
                  ),
                ),
              ),
              Text('${post.likedBy.length}'),
              IconButton(
                tooltip: 'Commenti',
                onPressed: () => showCommentsSheet(context, post.id),
                icon: const Icon(Icons.mode_comment_outlined),
              ),
              Text('${post.comments.length}'),
              const Spacer(),
              if (post.canNavigate)
                IconButton(
                  tooltip: 'Naviga verso il luogo',
                  onPressed: _openNavigation,
                  icon: const Icon(Icons.public, color: AppColors.sea),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.description),
                if (post.hashtags.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.hashtags.map((tag) => '#$tag').join(' '),
                    style: const TextStyle(
                      color: AppColors.strait,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
