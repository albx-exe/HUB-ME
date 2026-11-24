import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../onboarding/onboarding_screen.dart';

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
            'L’operazione non si può annullare.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.messinaRed),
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
          SnackBar(content: Text('Cancellazione incompleta: $error')));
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
          Row(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: AppColors.strait,
                foregroundImage: photo == null ? null : NetworkImage(photo),
                onForegroundImageError: photo == null ? null : (_, _) {},
                child: Text(
                  user.displayName.characters.firstOrNull ?? '?',
                  style: const TextStyle(color: Colors.white, fontSize: 26),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.displayName, style: text.titleLarge),
                    Text(
                      user.isDemo ? 'Modalità Demo' : 'Account Google',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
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
                  leading: Icon(session.database.isLocalOnly
                      ? Icons.phone_android
                      : Icons.cloud_done_outlined),
                  title: Text(session.database.isLocalOnly
                      ? 'Dati solo su questo telefono'
                      : 'Dati salvati su JSONBin.io'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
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
            style: TextButton.styleFrom(
                foregroundColor: AppColors.messinaRed),
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Cancella i miei dati'),
          ),
        ],
      ),
    );
  }
}
