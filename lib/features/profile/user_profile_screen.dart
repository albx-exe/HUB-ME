import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../widgets/decor.dart';
import '../feed/post_card.dart';
import 'connections_screen.dart';
import 'social_widgets.dart';

/// Profilo pubblico di un utente: foto, nome, bio, email (se l'ha resa
/// pubblica), seguiti, follower, stato "Amici" e i suoi post.
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.userId,
    required this.fallbackName,
  });

  final String userId;

  /// Nome copiato nel post, usato se il profilo non si può leggere.
  final String fallbackName;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final Future<UserAccount?> _profile = _load();

  Future<UserAccount?> _load() async {
    final known = context.read<FeedProvider>().userById(widget.userId);
    if (known != null) return known;
    try {
      return await context.read<SessionProvider>().store.fetchUser(
        widget.userId,
      );
    } on JsonBinException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final feed = context.watch<FeedProvider>();
    final me = session.user;
    final isMe = me?.id == widget.userId;
    final posts = feed.postsBy(widget.userId);
    final relation = feed.relationTo(widget.userId);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: context.decorative ? Colors.white : null,
        title: const Text('Profilo'),
      ),
      body: FutureBuilder(
        future: _profile,
        builder: (context, snapshot) {
          final user = isMe
              ? me
              : feed.userById(widget.userId) ?? snapshot.data;
          final name = user?.displayName ?? widget.fallbackName;
          final email = user?.showEmail == true ? user?.email : null;
          final onHeader = context.decorative;
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              CurvedHeader(
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.paddingOf(context).top + kToolbarHeight,
                  20,
                  44,
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: onHeader ? Colors.white : context.ink,
                      ),
                      child: UserAvatar(
                        name: name,
                        photo: user?.photoUrl,
                        radius: 44,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: onHeader ? Colors.white : null),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        UserTypeBadge(type: user?.userType, onPhoto: true),
                        RelationBadge(relation: relation, onPhoto: true),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SocialCounters(
                      posts: posts.length,
                      following: user?.following.length ?? 0,
                      followers: feed.followerCount(widget.userId),
                      onHeader: true,
                      onTapFollowing: isMe ? () => _openConnections(0) : null,
                      onTapFollowers: isMe ? () => _openConnections(2) : null,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (snapshot.connectionState != ConnectionState.done &&
                        !isMe)
                      const LinearProgressIndicator(),
                    if (user != null && user.bio.isNotEmpty) ...[
                      Text(user.bio, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                    ],
                    if (email != null)
                      Center(
                        child: SelectableText(
                          email,
                          style: TextStyle(color: context.accent),
                        ),
                      ),
                    if (!isMe) ...[
                      const SizedBox(height: 12),
                      FollowButton(userId: widget.userId),
                      const SizedBox(height: 6),
                      Text(
                        switch (relation) {
                          Relation.friend =>
                            'Vi seguite a vicenda: siete amici e i suoi post '
                                'compaiono per primi nel tuo feed.',
                          Relation.follower =>
                            'Ti segue: se lo segui anche tu diventate amici.',
                          _ =>
                            'Se vi seguite a vicenda diventate amici: i suoi '
                                'post compariranno per primi nel feed.',
                        },
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: context.muted),
                      ),
                    ],
                    const SizedBox(height: 8),
                    SectionTitle(
                      title: 'Post',
                      subtitle: posts.isEmpty
                          ? null
                          : '${posts.length} pubblicati',
                      icon: Icons.photo_library_outlined,
                    ),
                    if (posts.isEmpty)
                      const SizedBox(
                        height: 260,
                        child: EmptyState(
                          icon: Icons.photo_camera_outlined,
                          title: 'Ancora nessun post',
                          satellites: [Icons.favorite_border, Icons.place],
                        ),
                      ),
                    for (final post in posts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: PostCard(key: ValueKey(post.id), post: post),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openConnections(int tab) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => ConnectionsScreen(initialTab: tab)),
  );
}
