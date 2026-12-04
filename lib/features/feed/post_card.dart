import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/post.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../models/user_account.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_image.dart';
import '../../widgets/media_carousel.dart';
import '../../widgets/rating_heart.dart';
import '../navigation/navigation_screen.dart';
import 'comments_sheet.dart';
import '../profile/social_widgets.dart';
import '../profile/user_profile_screen.dart';
import 'post_detail_screen.dart';

/// Azioni comuni a scheda e dettaglio del post.
mixin PostActions<T extends StatefulWidget> on State<T> {
  Post get post;

  Future<void> rate(int value) async {
    final user = context.read<SessionProvider>().user;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<FeedProvider>().rate(post, user, value);
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void openNavigation() {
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

  /// Vero se il post è stato eliminato.
  Future<bool> confirmDelete() async {
    final feed = context.read<FeedProvider>();
    final myId = context.read<SessionProvider>().user?.id;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminare il post?'),
        content: const Text('Spariranno anche voti e commenti.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    try {
      if (post.authorId == myId) {
        await feed.delete(post);
      } else {
        await feed.adminDelete(post);
      }
      return true;
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return false;
    }
  }
}

/// Anteprima del post nel feed. Un tocco apre il dettaglio, due tocchi
/// danno 5 cuori.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post});

  final Post post;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with PostActions {
  bool _showHeart = false;

  @override
  Post get post => widget.post;

  void _openDetail() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => PostDetailScreen(postId: post.id)),
  );

  @override
  Widget build(BuildContext context) {
    final userId = context.select<SessionProvider, String?>((s) => s.user?.id);
    final isMine =
        post.authorId == userId ||
        context.select<SessionProvider, bool>((s) => s.isAdmin);
    final credit = post.imageCredit;
    final placeName = post.placeName;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: softShadow(context),
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PostHeader(
              post: post,
              trailing: isMine
                  ? PopupMenuButton<String>(
                      tooltip: 'Altre azioni',
                      onSelected: (_) => confirmDelete(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Elimina post'),
                        ),
                      ],
                    )
                  : null,
            ),
            // Post di solo testo: niente riquadro della foto, layout compatto
            // con recensione, descrizione, hashtag e commenti.
            if (post.hasMedia)
              GestureDetector(
                onTap: _openDetail,
                onDoubleTap: () {
                  rate(5);
                  setState(() => _showHeart = true);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MediaCarousel(
                            media: post.allMedia,
                            itemBuilder: mediaPreview,
                          ),
                          if (placeName != null) ...[
                            const IgnorePointer(child: PhotoScrim()),
                            Align(
                              alignment: Alignment.bottomLeft,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  10,
                                  0,
                                  10,
                                  credit == null ? 10 : 30,
                                ),
                                child: HubPill(
                                  label: placeName,
                                  icon: Icons.place,
                                  color: AppColors.violetLight,
                                  onPhoto: true,
                                ),
                              ),
                            ),
                          ],
                          if (credit != null)
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Container(
                                margin: const EdgeInsets.all(8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  credit,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                  ),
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
                                  if (mounted) {
                                    setState(() => _showHeart = false);
                                  }
                                },
                                builder: (_, value, child) =>
                                    Transform.scale(scale: value, child: child),
                                child: const Icon(
                                  Icons.favorite,
                                  size: 110,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (!post.hasMedia)
              InkWell(
                onTap: _openDetail,
                onDoubleTap: () => rate(5),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: PostText(post: post, maxLines: 6),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, post.hasMedia ? 0 : 6),
              child: Row(
                children: [
                  Flexible(
                    child: RatingHeart(
                      average: post.averageRating,
                      count: post.ratings.length,
                      myRating: post.ratings[userId],
                      onRate: rate,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Commenti',
                    onPressed: () => showCommentsSheet(context, post.id),
                    icon: const Icon(Icons.mode_comment_outlined),
                  ),
                  Text('${post.comments.length}'),
                  const Spacer(),
                  if (post.canNavigate && post.hasMedia)
                    IconButton(
                      tooltip: 'Naviga verso il luogo',
                      onPressed: openNavigation,
                      icon: Icon(Icons.public, color: context.accent),
                    ),
                ],
              ),
            ),
            if (post.hasMedia)
              InkWell(
                onTap: _openDetail,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: PostText(post: post, maxLines: 3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Autore, luogo, data e badge (solo amici, preferito, amico, seguito).
class PostHeader extends StatelessWidget {
  const PostHeader({super.key, required this.post, this.trailing});

  final Post post;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final placeName = post.placeName;
    context.select<SessionProvider, int>((s) => s.user?.following.length ?? 0);
    final relation = context.watch<FeedProvider>().relationTo(post.authorId);
    return ListTile(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => UserProfileScreen(
            userId: post.authorId,
            fallbackName: post.authorName,
          ),
        ),
      ),
      leading: UserAvatar(name: post.authorName, photo: post.authorPhotoUrl),
      // Wrap: con testi grandi i badge vanno a capo invece di uscire.
      title: Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            post.authorName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (post.isPrivate)
            HubPill(
              label: 'Solo amici',
              icon: Icons.lock_outline,
              color: context.muted,
              dense: true,
            ),
          if (post.localFavorite)
            HubPill(
              label: 'Preferito dei Messinesi',
              icon: Icons.favorite,
              color: context.warm,
              dense: true,
            ),
          // Discreto: "Amico" o "Seguito" accanto al nome.
          if (relation == Relation.friend || relation == Relation.following)
            HubPill(
              label: relation == Relation.friend ? 'Amico' : 'Seguito',
              icon: relation == Relation.friend
                  ? Icons.handshake
                  : Icons.how_to_reg,
              color: relation == Relation.friend ? context.warm : null,
              dense: true,
            ),
          if (post.authorType == UserType.messinese)
            const UserTypeBadge(type: UserType.messinese),
        ],
      ),
      subtitle: Text(
        [?placeName, formatAge(post.createdAt, DateTime.now())].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
    );
  }
}

class PostText extends StatelessWidget {
  const PostText({super.key, required this.post, this.maxLines});

  final Post post;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        post.description,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
      if (post.hashtags.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          post.hashtags.map((tag) => '#$tag').join(' '),
          style: TextStyle(color: context.accent, fontWeight: FontWeight.w600),
        ),
      ],
    ],
  );
}

/// Foto del profilo, oppure l'iniziale del nome.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photo,
    this.radius = 20,
  });

  final String name;
  final String? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = photo;
    final hasPhoto =
        url != null && (url.startsWith('/') || HubImage.networkEnabled);
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.strait,
      child: hasPhoto
          ? ClipOval(
              child: SizedBox.square(
                dimension: radius * 2,
                child: HubImage(url),
              ),
            )
          : Text(
              name.characters.firstOrNull?.toUpperCase() ?? '?',
              style: TextStyle(color: Colors.white, fontSize: radius * 0.8),
            ),
    );
  }
}
