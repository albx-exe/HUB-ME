import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../feed/post_card.dart';

/// Profilo pubblico di un utente: foto, nome, bio, email (se l'ha resa
/// pubblica) e i suoi post dal più recente.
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
    final me = session.user;
    final isMe = me?.id == widget.userId;
    final isFriend = me?.friends.contains(widget.userId) ?? false;
    final posts = context.watch<FeedProvider>().postsBy(widget.userId);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profilo')),
      body: FutureBuilder(
        future: _profile,
        builder: (context, snapshot) {
          final user = isMe ? me : snapshot.data;
          final name = user?.displayName ?? widget.fallbackName;
          final email = user?.showEmail == true ? user?.email : null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      UserAvatar(name: name, photo: user?.photoUrl, radius: 44),
                      const SizedBox(height: 12),
                      Text(name, style: text.titleLarge),
                      if (user != null && user.bio.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(user.bio, textAlign: TextAlign.center),
                      ],
                      if (email != null) ...[
                        const SizedBox(height: 8),
                        SelectableText(
                          email,
                          style: TextStyle(color: context.accent),
                        ),
                      ],
                      if (snapshot.connectionState != ConnectionState.done &&
                          !isMe)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(),
                        ),
                      if (!isMe) ...[
                        const SizedBox(height: 14),
                        isFriend
                            ? OutlinedButton.icon(
                                onPressed: () =>
                                    session.toggleFriend(widget.userId),
                                icon: const Icon(Icons.how_to_reg),
                                label: const Text('Amici'),
                              )
                            : FilledButton.icon(
                                onPressed: () =>
                                    session.toggleFriend(widget.userId),
                                icon: const Icon(Icons.person_add_alt),
                                label: const Text('Aggiungi agli amici'),
                              ),
                        const SizedBox(height: 4),
                        Text(
                          'I post degli amici compaiono per primi nel feed.',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Post (${posts.length})', style: text.titleMedium),
              const SizedBox(height: 8),
              if (posts.isEmpty) const Text('Ancora nessun post.'),
              for (final post in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PostCard(key: ValueKey(post.id), post: post),
                ),
            ],
          );
        },
      ),
    );
  }
}
