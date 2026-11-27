import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/format_utils.dart';
import '../../models/itinerary.dart';
import '../../providers/adventure_provider.dart';
import '../../services/jsonbin_service.dart';
import 'itinerary_editor_screen.dart';

/// Aggiunge una tappa a un itinerario esistente o a uno nuovo.
Future<void> addToAdventure(
  BuildContext context,
  ItineraryStop stop, {
  DateTime? suggestedDate,
}) async {
  final adventure = context.read<AdventureProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  if (adventure.itineraries.isEmpty) await adventure.load();
  if (!context.mounted) return;

  // Restituisce un itinerario, oppure false per crearne uno nuovo.
  final choice = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final itinerary in adventure.itineraries)
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: Text(itinerary.title),
              subtitle: Text(
                formatRange(itinerary.startDate, itinerary.endDate),
              ),
              onTap: () => Navigator.pop(context, itinerary),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Nuovo programma'),
            onTap: () => Navigator.pop(context, false),
          ),
        ],
      ),
    ),
  );
  if (choice is Itinerary) {
    try {
      await adventure.addStop(choice, stop);
      messenger.showSnackBar(
        SnackBar(content: Text('Aggiunto a “${choice.title}”.')),
      );
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  } else if (choice == false) {
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ItineraryEditorScreen(
          initialStops: [stop],
          initialDate: suggestedDate,
        ),
      ),
    );
  }
}
