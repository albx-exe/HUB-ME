import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../widgets/hub_logo.dart';

/// Sfondo del dialog di consenso, mostrato subito dopo l'accesso.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final session = context.read<SessionProvider>();
    final choice = await showDialog<PrivacyChoice>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PrivacyDialog(),
    );
    // Rifiuto o tasto Indietro: si torna al login senza salvare nulla.
    if (choice == null) {
      await session.signOut();
    } else {
      await session.acceptPrivacy(allowSensors: choice.allowSensors);
    }
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: NightBackdrop());
}

class PrivacyChoice {
  const PrivacyChoice({required this.allowSensors});
  final bool allowSensors;
}

/// Consenso esplicito (GDPR): nessuna casella è già selezionata e i sensori
/// si possono rifiutare continuando a usare l'app.
class PrivacyDialog extends StatefulWidget {
  const PrivacyDialog({super.key});

  @override
  State<PrivacyDialog> createState() => _PrivacyDialogState();
}

class _PrivacyDialogState extends State<PrivacyDialog> {
  bool _accepted = false;
  bool _sensors = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      icon: Icon(Icons.shield_outlined, color: context.accent),
      title: const Text('La tua privacy'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Point(
            icon: Icons.cloud_outlined,
            text:
                'Su JSONBin.io salviamo nome, foto del profilo, interessi, '
                'post, commenti, itinerari, chi segui e se sei messinese o '
                'turista. L’email si salva solo se scegli di '
                'mostrarla nel profilo; gli '
                'interessi religiosi o scritti da te restano sul telefono. '
                'Per i premi salviamo quali posti hai visitato e quando, '
                'non la tua posizione.',
          ),
          const _Point(
            icon: Icons.public,
            text:
                'Post, commenti e nome sono visibili agli altri utenti. '
                'Non pubblicare dati personali o riservati.',
          ),
          const _Point(
            icon: Icons.auto_awesome_outlined,
            text:
                'Per hashtag e sintesi inviamo a Groq i testi di post e '
                'commenti e il nome del luogo, senza il nome degli autori.',
          ),
          const _Point(
            icon: Icons.map_outlined,
            text:
                'Mappe (CARTO, dati OpenStreetMap) e foto (Wikimedia, '
                'Cloudinary e siti indicati nei post) ricevono il tuo indirizzo '
                'IP e, per le mappe, l’area visualizzata. Foto e video che '
                'pubblichi vengono caricati su Cloudinary.',
          ),
          const _Point(
            icon: Icons.delete_outline,
            text:
                'Dal profilo puoi revocare il consenso ai sensori e '
                'cancellare i tuoi dati in qualsiasi momento.',
          ),
          const Divider(),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _accepted,
            onChanged: (value) => setState(() => _accepted = value ?? false),
            title: const Text('Ho letto l’informativa e accetto'),
            subtitle: const Text('Necessario per usare l’app'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _sensors,
            onChanged: (value) => setState(() => _sensors = value ?? false),
            title: const Text('Consento GPS, bussola e giroscopio'),
            subtitle: const Text(
              'Facoltativo. Per il Radar Bussola: posizione e movimenti '
              'si usano solo con l’app aperta e non vengono salvati.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Rifiuta ed esci'),
        ),
        FilledButton(
          onPressed: _accepted
              ? () => Navigator.pop(
                  context,
                  PrivacyChoice(allowSensors: _sensors),
                )
              : null,
          child: const Text('Continua'),
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.sea),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
