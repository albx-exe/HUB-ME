import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../widgets/decor.dart';
import '../feed/post_card.dart';
import 'social_widgets.dart';
import 'user_profile_screen.dart';

/// Le persone dell'utente: tutti i seguiti, solo gli amici (seguiti che
/// ricambiano) e i follower.
class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key, this.initialTab = 0});

  /// 0 Tutti i seguiti, 1 Amici, 2 Follower.
  final int initialTab;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    final feed = context.read<FeedProvider>();
    // Servono i profili per sapere chi ricambia.
    if (feed.posts.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => feed.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedProvider>();
    final me = context.watch<SessionProvider>().user;
    if (me == null) return const Scaffold();
    final following = feed.followingProfiles;
    // Seguiti il cui profilo non è (ancora) nel database.
    final unknown = me.following.length - following.length;
    final friends = feed.friends;
    final followers = feed.followersOf(me.id);
    final (people, emptyTitle, emptyMessage, emptyIcon) = switch (_tab) {
      1 => (
        friends,
        'Ancora nessun amico',
        'Quando qualcuno che segui ti segue a sua volta, diventate amici.',
        Icons.handshake_outlined,
      ),
      2 => (
        followers,
        'Ancora nessun follower',
        'Pubblica i tuoi posti del cuore: chi li apprezza ti seguirà.',
        Icons.people_outline,
      ),
      _ => (
        following,
        'Non segui ancora nessuno',
        'Tocca il nome di un autore nel feed e premi “Segui”.',
        Icons.person_add_alt,
      ),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Seguiti e amici')),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                for (final (index, label, icon) in [
                  (
                    0,
                    'Tutti i seguiti (${me.following.length})',
                    Icons.how_to_reg,
                  ),
                  (1, 'Amici (${friends.length})', Icons.handshake),
                  (2, 'Follower (${followers.length})', Icons.people),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterPill(
                      label: label,
                      icon: icon,
                      selected: _tab == index,
                      onTap: () => setState(() => _tab = index),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: feed.isLoading && people.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (var i = 0; i < 4; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: Shimmer(
                            child: Row(
                              children: [
                                SkeletonBox(width: 48, height: 48, radius: 24),
                                SizedBox(width: 12),
                                Expanded(child: SkeletonBox(height: 16)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  )
                : people.isEmpty
                ? EmptyState(
                    icon: emptyIcon,
                    title: emptyTitle,
                    message: emptyMessage,
                    satellites: const [Icons.favorite, Icons.chat_bubble],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    children: [
                      for (final user in people) _PersonTile(user: user),
                      if (_tab == 0 && unknown > 0)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            '+ $unknown profili non ancora disponibili offline.',
                            style: TextStyle(color: context.muted),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.user});

  final UserAccount user;

  @override
  Widget build(BuildContext context) {
    final relation = context.watch<FeedProvider>().relationTo(user.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => UserProfileScreen(
              userId: user.id,
              fallbackName: user.displayName,
            ),
          ),
        ),
        leading: UserAvatar(
          name: user.displayName,
          photo: user.photoUrl,
          radius: 24,
        ),
        title: Text(
          user.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              RelationBadge(relation: relation),
              UserTypeBadge(type: user.userType),
            ],
          ),
        ),
        trailing: FollowButton(userId: user.id, compact: true),
      ),
    );
  }
}
