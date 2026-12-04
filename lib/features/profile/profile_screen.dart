import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/jsonbin_service.dart';
import '../onboarding/onboarding_screen.dart';
import '../feed/post_card.dart';
import '../../widgets/decor.dart';
import '../onboarding/user_type_screen.dart';
import '../../providers/challenge_provider.dart';
import '../../services/points_service.dart';
import '../rewards/rewards_screen.dart';
import 'connections_screen.dart';
import 'drafts_screen.dart';
import 'edit_profile_screen.dart';
import 'social_widgets.dart';
import 'services_screen.dart';

/// Profilo: interessi, consensi, uscita e cancellazione dei dati.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _delete(BuildContext context) async {
    final session = context.read<SessionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancellare i tuoi dati?'),
        content: const Text(
          'Elimineremo profilo, post, commenti, “mi piace” e itinerari. '
          'L’operazione non si può annullare.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.messinaRed,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancella'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await session.deleteAccount();
      navigator.popUntil((route) => route.isFirst);
    } on JsonBinException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Cancellazione incompleta: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final user = session.user;
    if (user == null) return const Scaffold();
    final photo = user.photoUrl;
    final text = Theme.of(context).textTheme;
    final feed = context.watch<FeedProvider>();
    final challenges = context.watch<ChallengeProvider>();
    final onHeader = context.decorative;
    void openConnections(int tab) => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ConnectionsScreen(initialTab: tab),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Profilo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: CurvedHeader(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: onHeader ? Colors.white : context.ink,
                        ),
                        child: UserAvatar(
                          name: user.displayName,
                          photo: photo,
                          radius: 34,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName,
                              style: text.titleLarge?.copyWith(
                                color: onHeader ? Colors.white : null,
                              ),
                            ),
                            Text(
                              user.isDemo ? 'Modalità Demo' : 'Account Google',
                              style: TextStyle(
                                color: onHeader
                                    ? Colors.white70
                                    : context.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            UserTypeBadge(type: user.userType, onPhoto: true),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Modifica profilo',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                  if (user.bio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      user.bio,
                      style: TextStyle(color: onHeader ? Colors.white : null),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SocialCounters(
                    posts: feed.postsBy(user.id).length,
                    following: user.following.length,
                    followers: feed.followerCount(user.id),
                    onHeader: true,
                    onTapFollowing: () => openConnections(0),
                    onTapFollowers: () => openConnections(2),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Seguiti e amici'),
                  subtitle: Text(
                    '${feed.friends.length} amici · '
                    '${user.following.length} seguiti',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openConnections(0),
                ),
                ListTile(
                  leading: const Icon(Icons.stars_rounded),
                  title: const Text('Punti, sconti e sfide'),
                  subtitle: Text(
                    '${challenges.myBalance}/${PointsService.maxPoints} punti'
                    '${challenges.invitations.isEmpty ? '' : ' · ${challenges.invitations.length} inviti'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const RewardsScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: const Text('Le mie bozze'),
                  subtitle: Text(switch (feed.myDrafts.length) {
                    0 => 'Nessuna bozza',
                    1 => '1 bozza da finire',
                    final n => '$n bozze da finire',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const DraftsScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    user.userType == UserType.turista
                        ? Icons.luggage_outlined
                        : Icons.home_work_outlined,
                  ),
                  title: const Text('Chi sei'),
                  subtitle: Text(
                    user.userType == null
                        ? 'Non ancora scelto: messinese o turista?'
                        : user.userType!.label,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const UserTypeScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final interest in user.interests)
                Chip(label: Text(interest.label)),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.interests_outlined),
                  title: const Text('Modifica interessi'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const OnboardingScreen(isEditing: true),
                    ),
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.explore_outlined),
                  title: const Text('GPS, bussola e giroscopio'),
                  subtitle: const Text('Consenso per il Radar Bussola'),
                  value: session.sensorsAllowed,
                  onChanged: session.setSensorsAllowed,
                ),
                ListTile(
                  leading: Icon(
                    session.store.isLocalOnly
                        ? Icons.phone_android
                        : Icons.cloud_done_outlined,
                  ),
                  title: Text(
                    session.store.isLocalOnly
                        ? 'Dati solo su questo telefono'
                        : 'Dati salvati su JSONBin.io',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.network_check),
                  title: const Text('Verifica servizi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ServicesScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Aspetto',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Auto'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Chiaro'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Scuro'),
                      ),
                    ],
                    selected: {context.watch<ThemeProvider>().mode},
                    onSelectionChanged: (value) =>
                        context.read<ThemeProvider>().setMode(value.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.visibility_outlined),
                  title: const Text('Modalità ipovedenti'),
                  subtitle: const Text('Contrasto alto e testi più grandi'),
                  value: context.watch<ThemeProvider>().lowVision,
                  onChanged: context.read<ThemeProvider>().setLowVision,
                ),
                if (user.email != null)
                  SwitchListTile(
                    secondary: const Icon(Icons.alternate_email),
                    title: const Text('Mostra la mia email nel profilo'),
                    subtitle: Text(user.email!),
                    value: user.showEmail,
                    onChanged: session.setShowEmail,
                  ),
              ],
            ),
          ),
          if (session.isAdmin) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings),
                title: const Text('Amministratore'),
                subtitle: const Text(
                  'Puoi eliminare qualsiasi post dal menu o dal dettaglio.',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final removed = await context
                          .read<FeedProvider>()
                          .purgeDemo();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Eliminati $removed post demo.'),
                        ),
                      );
                    } on JsonBinException catch (error) {
                      messenger.showSnackBar(
                        SnackBar(content: Text(error.message)),
                      );
                    }
                  },
                  child: const Text('Pulisci demo'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await session.signOut();
              navigator.popUntil((route) => route.isFirst);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Esci'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: context.alert),
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Cancella i miei dati'),
          ),
        ],
      ),
    );
  }
}
