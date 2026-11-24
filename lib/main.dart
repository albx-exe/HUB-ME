import 'package:material_ui/material_ui.dart';

import 'core/config/api_config.dart';
import 'core/constants/app_constants.dart';

void main() => runApp(const HubMeApp());

/// Avvio provvisorio della fase 1: mostra se le chiavi sono state lette.
/// Nella fase 3 sarà sostituito da tema, login e navigazione.
class HubMeApp extends StatelessWidget {
  const HubMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF004E89)),
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text(AppConstants.appName)),
        body: ListView(
          children: [
            _ConfigTile('JSONBin.io', ApiConfig.isJsonBinConfigured),
            _ConfigTile('Groq', ApiConfig.isGroqConfigured),
            _ConfigTile('Google Sign-In', ApiConfig.isGoogleConfigured),
          ],
        ),
      ),
    );
  }
}

class _ConfigTile extends StatelessWidget {
  const _ConfigTile(this.name, this.isReady);

  final String name;
  final bool isReady;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(isReady ? Icons.check_circle : Icons.info_outline),
      title: Text(name),
      subtitle: Text(isReady ? 'Configurato' : 'Non configurato: modalità demo'),
    );
  }
}
