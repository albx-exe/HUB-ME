import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../widgets/decor.dart';

/// Badge del rapporto con un utente: "Amici" se vi seguite a vicenda,
/// "Seguito" se lo segui solo tu, "Ti segue" se è lui a seguirti.
class RelationBadge extends StatelessWidget {
  const RelationBadge({
    super.key,
    required this.relation,
    this.dense = true,
    this.onPhoto = false,
  });

  final Relation relation;
  final bool dense;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) => switch (relation) {
    Relation.friend => HubPill(
      label: 'Amici',
      icon: Icons.handshake,
      color: context.warm,
      dense: dense,
      onPhoto: onPhoto,
    ),
    Relation.following => HubPill(
      label: 'Seguito',
      icon: Icons.how_to_reg,
      dense: dense,
      onPhoto: onPhoto,
    ),
    Relation.follower => HubPill(
      label: 'Ti segue',
      icon: Icons.person_outline,
      color: AppColors.cyan,
      dense: dense,
      onPhoto: onPhoto,
    ),
    Relation.none => const SizedBox.shrink(),
  };
}

/// Pulsante "Segui" / "Seguito", che diventa "Amici" se c'è reciprocità.
class FollowButton extends StatelessWidget {
  const FollowButton({super.key, required this.userId, this.compact = false});

  final String userId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Si ricostruisce quando cambiano i seguiti dell'utente attuale.
    context.select<SessionProvider, int>((s) => s.user?.following.length ?? 0);
    final relation = context.watch<FeedProvider>().relationTo(userId);
    final session = context.read<SessionProvider>();
    final iFollow =
        relation == Relation.following || relation == Relation.friend;
    final label = switch (relation) {
      Relation.friend => 'Amici',
      Relation.following => 'Seguito',
      Relation.follower => 'Ricambia',
      Relation.none => 'Segui',
    };
    final icon = switch (relation) {
      Relation.friend => Icons.handshake,
      Relation.following => Icons.how_to_reg,
      _ => Icons.person_add_alt_1,
    };
    final style = compact
        ? const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, 38)),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 12),
            ),
          )
        : null;
    Future<void> toggle() async {
      if (iFollow && relation == Relation.friend) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Smettere di seguire?'),
            content: const Text(
              'Non sarete più amici: i suoi post non compariranno più '
              'per primi nel tuo feed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Non seguire più'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
      }
      await session.toggleFollow(userId);
    }

    return Semantics(
      hint: iFollow ? 'Tocca per non seguire più' : 'Tocca per seguire',
      child: iFollow
          ? OutlinedButton.icon(
              style: style,
              onPressed: toggle,
              icon: Icon(icon),
              label: Text(label),
            )
          : FilledButton.icon(
              style: style,
              onPressed: toggle,
              icon: Icon(icon),
              label: Text(label),
            ),
    );
  }
}

/// Contatori "Post", "Seguiti" e "Follower" del profilo.
class SocialCounters extends StatelessWidget {
  const SocialCounters({
    super.key,
    required this.posts,
    required this.following,
    required this.followers,
    this.onTapFollowing,
    this.onTapFollowers,
    this.onHeader = false,
  });

  final int posts;
  final int following;
  final int followers;
  final VoidCallback? onTapFollowing;
  final VoidCallback? onTapFollowers;

  /// Sopra l'intestazione colorata: testo bianco.
  final bool onHeader;

  @override
  Widget build(BuildContext context) {
    final white = onHeader && context.decorative;
    Widget counter(int value, String label, VoidCallback? onTap) => Expanded(
      child: Semantics(
        button: onTap != null,
        label: '$value $label',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Text(
                  '$value',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: white ? Colors.white : context.ink,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: white ? Colors.white70 : context.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        counter(posts, 'Post', null),
        counter(following, 'Seguiti', onTapFollowing),
        counter(followers, 'Follower', onTapFollowers),
      ],
    );
  }
}

/// Badge "Messinese" o "Turista".
class UserTypeBadge extends StatelessWidget {
  const UserTypeBadge({super.key, required this.type, this.onPhoto = false});

  final UserType? type;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) => switch (type) {
    UserType.messinese => HubPill(
      label: 'Messinese',
      icon: Icons.home_work_outlined,
      color: context.warm,
      dense: true,
      onPhoto: onPhoto,
    ),
    UserType.turista => HubPill(
      label: 'Turista',
      icon: Icons.luggage_outlined,
      color: AppColors.cyan,
      dense: true,
      onPhoto: onPhoto,
    ),
    null => const SizedBox.shrink(),
  };
}
