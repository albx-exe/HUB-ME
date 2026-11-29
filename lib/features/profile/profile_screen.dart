import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/jsonbin_service.dart';
import '../onboarding/onboarding_screen.dart';
import '../feed/post_card.dart';
import 'edit_profile_screen.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('Profilo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(
                        name: user.displayName,
                        photo: photo,
                        radius: 34,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.displayName, style: text.titleLarge),
                            Text(
                              user.isDemo ? 'Modalità Demo' : 'Account Google',
                              style: TextStyle(color: context.muted),
                            ),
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
                    const SizedBox(height: 14),
                    Text(user.bio),
                  ],
                ],
              ),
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
