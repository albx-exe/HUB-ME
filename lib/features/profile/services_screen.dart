import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/groq_service.dart';

/// Controlla dal vivo le API, senza mai mostrare le chiavi.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  late Future<String?> _database;
  late Future<String?> _groq;

  @override
  void initState() {
    super.initState();
    _check();
  }

  void _check() {
    _database = context.read<SessionProvider>().database.check();
    _groq = context.read<GroqService>().check();
  }

  @override
  Widget build(BuildContext context) {
    final google = context.read<SessionProvider>().auth.isGoogleAvailable;
    return Scaffold(
      appBar: AppBar(title: const Text('Verifica servizi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ServiceTile(name: 'JSONBin.io', result: _database),
          _ServiceTile(name: 'Groq', result: _groq),
          ListTile(
            leading: Icon(
              google ? Icons.info_outline : Icons.error_outline,
              color: google ? AppColors.sea : context.alert,
            ),
            title: const Text('Google Sign-In'),
            subtitle: Text(
              google
                  ? 'ID presente: si verifica facendo l’accesso'
                  : 'Non configurato',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => setState(_check),
            icon: const Icon(Icons.refresh),
            label: const Text('Controlla di nuovo'),
          ),
        ],
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.name, required this.result});

  final String name;

  /// Messaggio d'errore; null se il servizio funziona.
  final Future<String?> result;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: result,
    builder: (context, snapshot) {
      final isDone = snapshot.connectionState == ConnectionState.done;
      final error = snapshot.data;
      return ListTile(
        leading: !isDone
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(),
              )
            : Icon(
                error == null ? Icons.check_circle : Icons.error_outline,
                color: error == null ? AppColors.sea : context.alert,
              ),
        title: Text(name),
        subtitle: Text(!isDone ? 'Controllo in corso…' : error ?? 'Funziona'),
      );
    },
  );
}
