import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/itinerary.dart';
import '../../providers/adventure_provider.dart';
import '../../services/jsonbin_service.dart';
import 'itinerary_editor_screen.dart';

/// Un'avventura: tappe da spuntare oppure, se conclusa, il suo ricordo.
class AdventureDetailScreen extends StatelessWidget {
  const AdventureDetailScreen({super.key, required this.id});

  final String id;

  /// Esegue un salvataggio mostrando l'eventuale errore.
  Future<bool> _try(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      return true;
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return false;
    }
  }

  Future<void> _complete(BuildContext context, Itinerary itinerary) async {
    final adventure = context.read<AdventureProvider>();
    final kept = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _CompleteDialog(itinerary),
    );
    if (kept == null || !context.mounted) return;
    await _try(context, () => adventure.complete(itinerary, kept));
  }

  Future<void> _delete(BuildContext context, Itinerary itinerary) async {
    final adventure = context.read<AdventureProvider>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          itinerary.isMemory
              ? 'Eliminare il ricordo?'
              : 'Eliminare il programma?',
        ),
        content: Text('“${itinerary.title}” non si potrà recuperare.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (await _try(context, () => adventure.delete(itinerary))) {
      navigator.pop();
    }
  }

  void _edit(BuildContext context, Widget editor) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => editor));

  @override
  Widget build(BuildContext context) {
    final adventure = context.watch<AdventureProvider>();
    final itinerary = adventure.byId(id);
    if (itinerary == null) return const Scaffold();
    final undone = itinerary.undoneStops;

    return Scaffold(
      appBar: AppBar(
        title: Text(itinerary.isMemory ? 'Ricordo' : 'Avventura'),
        actions: [
          if (!itinerary.isMemory)
            IconButton(
              tooltip: 'Modifica programma',
              onPressed: () =>
                  _edit(context, ItineraryEditorScreen(itinerary: itinerary)),
              icon: const Icon(Icons.edit_outlined),
            ),
          IconButton(
            tooltip: itinerary.isMemory
                ? 'Elimina ricordo'
                : 'Elimina programma',
            onPressed: () => _delete(context, itinerary),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            itinerary.title,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            formatRange(itinerary.startDate, itinerary.endDate),
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 16),
          for (final stop in itinerary.stops)
            if (itinerary.isMemory)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  stop.isDone ? Icons.check_circle : Icons.cancel,
                  color: stop.isDone ? AppColors.sea : context.alert,
                ),
                title: Text(stop.title),
                subtitle: Text(stop.isDone ? 'Fatta' : 'Non fatta'),
              )
            else
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: stop.isDone,
                title: Text(
                  stop.title,
                  style: TextStyle(
                    decoration: stop.isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
                onChanged: (value) => _try(
                  context,
                  () => adventure.setDone(id, stop.refId, value ?? false),
                ),
              ),
          const SizedBox(height: 24),
          if (!itinerary.isMemory)
            FilledButton.icon(
              onPressed: () => _complete(context, itinerary),
              icon: const Icon(Icons.flag),
              label: const Text('Concludi avventura'),
            )
          else if (undone.isNotEmpty)
            FilledButton.icon(
              onPressed: () => _edit(
                context,
                ItineraryEditorScreen(
                  initialTitle: '${itinerary.title} – bis',
                  initialStops: undone,
                ),
              ),
              icon: const Icon(Icons.replay),
              label: const Text('Rifai le tappe mancate'),
            ),
        ],
      ),
    );
  }
}

/// Sceglie quali tappe non fatte conservare nei Ricordi.
class _CompleteDialog extends StatefulWidget {
  const _CompleteDialog(this.itinerary);

  final Itinerary itinerary;

  @override
  State<_CompleteDialog> createState() => _CompleteDialogState();
}

class _CompleteDialogState extends State<_CompleteDialog> {
  final Set<String> _kept = {};

  @override
  Widget build(BuildContext context) {
    final undone = widget.itinerary.undoneStops;
    final done = widget.itinerary.doneCount;
    final keepsAll = _kept.length == undone.length;
    return AlertDialog(
      scrollable: true,
      title: const Text('Concludere l’avventura?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            done == 1
                ? 'Nei Ricordi andrà 1 tappa fatta.'
                : 'Nei Ricordi andranno $done tappe fatte.',
          ),
          if (undone.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Vuoi tenere anche queste, segnate con una X, per '
              'rifarle un’altra volta?',
            ),
            TextButton(
              onPressed: () => setState(() {
                if (keepsAll) {
                  _kept.clear();
                } else {
                  _kept.addAll(undone.map((stop) => stop.refId));
                }
              }),
              child: Text(keepsAll ? 'Non tenerne nessuna' : 'Tieni tutte'),
            ),
            for (final stop in undone)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _kept.contains(stop.refId),
                title: Text(stop.title),
                onChanged: (value) => setState(() {
                  if (value ?? false) {
                    _kept.add(stop.refId);
                  } else {
                    _kept.remove(stop.refId);
                  }
                }),
              ),
          ],
          if (done == 0 && _kept.isEmpty)
            Text(
              'Spunta almeno una tappa fatta o tienine una.',
              style: TextStyle(color: context.alert),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          // Un ricordo vuoto non servirebbe a nulla.
          onPressed: done == 0 && _kept.isEmpty
              ? null
              : () => Navigator.pop(context, _kept),
          child: const Text('Salva ricordo'),
        ),
      ],
    );
  }
}
