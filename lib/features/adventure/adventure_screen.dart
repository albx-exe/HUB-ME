import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/itinerary.dart';
import '../../providers/adventure_provider.dart';
import 'itinerary_editor_screen.dart';

/// "Programma Avventura": gli itinerari dell'utente.
class AdventureScreen extends StatefulWidget {
  const AdventureScreen({super.key});

  @override
  State<AdventureScreen> createState() => _AdventureScreenState();
}

class _AdventureScreenState extends State<AdventureScreen> {
  @override
  void initState() {
    super.initState();
    final adventure = context.read<AdventureProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) => adventure.load());
  }

  void _open([Itinerary? itinerary]) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ItineraryEditorScreen(itinerary: itinerary),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final adventure = context.watch<AdventureProvider>();
    final error = adventure.error;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.citrus,
        foregroundColor: AppColors.ink,
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('Nuovo programma'),
      ),
      body: RefreshIndicator(
        onRefresh: adventure.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text('Programma Avventura',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (error != null)
              Text(error,
                  style: const TextStyle(color: AppColors.messinaRed)),
            if (adventure.isLoading && adventure.itineraries.isEmpty)
              const LinearProgressIndicator()
            else if (adventure.itineraries.isEmpty && error == null)
              const Text('Crea il tuo primo itinerario: ti avviseremo 2 giorni '
                  'prima della partenza.'),
            for (final itinerary in adventure.itineraries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.strait,
                      child: Icon(Icons.hiking, color: Colors.white),
                    ),
                    title: Text(itinerary.title,
                        style:
                            const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${formatRange(itinerary.startDate, itinerary.endDate)}\n'
                        '${itinerary.stops.length} ${itinerary.stops.length == 1 ? 'tappa' : 'tappe'}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(itinerary),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
