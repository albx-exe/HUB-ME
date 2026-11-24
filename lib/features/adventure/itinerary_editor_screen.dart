import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/itinerary.dart';
import '../../models/place.dart';
import '../../providers/adventure_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/notification_service.dart';

/// Creazione e modifica di un itinerario.
class ItineraryEditorScreen extends StatefulWidget {
  const ItineraryEditorScreen({
    super.key,
    this.itinerary,
    this.initialStops = const [],
    this.initialDate,
  });

  final Itinerary? itinerary;
  final List<ItineraryStop> initialStops;
  final DateTime? initialDate;

  @override
  State<ItineraryEditorScreen> createState() => _ItineraryEditorScreenState();
}

class _ItineraryEditorScreenState extends State<ItineraryEditorScreen> {
  late final _title = TextEditingController(text: widget.itinerary?.title);
  late final List<ItineraryStop> _stops = [
    ...?widget.itinerary?.stops,
    ...widget.initialStops,
  ];
  late DateTime _start;
  late DateTime _end;
  List<Suggestion> _suggestions = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.itinerary;
    final today = DateUtils.dateOnly(DateTime.now());
    _start = existing?.startDate ??
        DateUtils.dateOnly(
            widget.initialDate ?? DateUtils.addDaysToDate(today, 7));
    _end = existing?.endDate ?? _start;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final range = await showDateRangePicker(
      context: context,
      // Un itinerario già iniziato deve poter essere modificato.
      firstDate: _start.isBefore(today) ? _start : today,
      lastDate: DateTime(today.year + 2, 12, 31),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range == null || !mounted) return;
    setState(() {
      _start = range.start;
      _end = range.end;
      _suggestions = [];
    });
  }

  void _add(ItineraryStop stop) {
    if (_stops.any((item) => item.refId == stop.refId)) return;
    setState(() {
      _stops.add(stop);
      _suggestions = _suggestions
          .where((item) => item.stop.refId != stop.refId)
          .toList();
    });
  }

  void _suggest() {
    final catalog = context.read<CatalogProvider>();
    final result = AdventureProvider.suggest(
      interests: context.read<SessionProvider>().user?.interests ?? {},
      places: catalog.places,
      events: catalog.events,
      current: _stops,
      start: _start,
      end: _end,
    );
    setState(() => _suggestions = result);
    if (result.isEmpty) {
      _show('Nessun nuovo consiglio: prova a cambiare date o interessi.');
    }
  }

  Itinerary? _build() {
    final user = context.read<SessionProvider>().user;
    if (user == null) return null;
    return Itinerary(
      id: widget.itinerary?.id ?? const Uuid().v4(),
      ownerId: user.id,
      title: _title.text.trim(),
      startDate: _start,
      endDate: _end,
      // Positivo e sotto 2^30: resta libero il bit dell'anteprima.
      notificationId:
          widget.itinerary?.notificationId ?? Random().nextInt(1 << 30),
      stops: _stops,
    );
  }

  Future<void> _save() async {
    final itinerary = _build();
    if (itinerary == null) return;
    if (itinerary.title.isEmpty) {
      _show('Dai un nome al programma.');
      return;
    }
    if (_stops.isEmpty) {
      _show('Aggiungi almeno una tappa.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      final result = await context.read<AdventureProvider>().save(itinerary);
      messenger.showSnackBar(SnackBar(
        content: Text(switch (result) {
          ReminderResult.scheduled => 'Salvato. Ti avviseremo il '
              '${formatDate(itinerary.reminderAt)} verso le '
              '${formatTime(itinerary.reminderAt)}.',
          ReminderResult.tooLate =>
            'Salvato. Mancano meno di 2 giorni: nessun promemoria.',
          ReminderResult.permissionDenied =>
            'Salvato, ma le notifiche non sono autorizzate.',
          ReminderResult.failed =>
            'Salvato, ma il promemoria non è stato programmato.',
        }),
      ));
      navigator.pop();
    } on JsonBinException catch (error) {
      _show(error.message);
    }
    if (mounted) setState(() => _isSaving = false);
  }

  Future<void> _delete(Itinerary itinerary) async {
    final navigator = Navigator.of(context);
    final adventure = context.read<AdventureProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminare il programma?'),
        content: Text('“${itinerary.title}” e il suo promemoria.'),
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
    if (confirmed != true) return;
    try {
      await adventure.delete(itinerary);
      navigator.pop();
    } on JsonBinException catch (error) {
      _show(error.message);
    }
  }

  Future<void> _preview() async {
    final itinerary = _build();
    if (itinerary == null) return;
    final result = await context
        .read<AdventureProvider>()
        .notifications
        .showPreview(itinerary);
    if (result != ReminderResult.scheduled) {
      _show('Notifica non disponibile o non autorizzata.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.itinerary;
    final places = context.watch<CatalogProvider>().places;
    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'Nuovo programma' : 'Modifica'),
        actions: [
          IconButton(
            tooltip: 'Anteprima promemoria',
            onPressed: _preview,
            icon: const Icon(Icons.notifications_active_outlined),
          ),
          if (existing != null)
            IconButton(
              tooltip: 'Elimina programma',
              onPressed: () => _delete(existing),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nome del programma',
              hintText: 'Es. Weekend sullo Stretto',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.date_range, color: AppColors.strait),
            title: Text(formatRange(_start, _end)),
            subtitle: const Text('Promemoria 2 giorni prima'),
            trailing: TextButton(
              onPressed: _pickDates,
              child: const Text('Cambia'),
            ),
          ),
          const Divider(),
          Text('Tappe', style: Theme.of(context).textTheme.titleMedium),
          if (_stops.isEmpty) const Text('Ancora nessuna tappa.'),
          for (final stop in _stops)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(stop.type == StopType.event
                  ? Icons.event
                  : Icons.place_outlined),
              title: Text(stop.title),
              trailing: IconButton(
                tooltip: 'Togli ${stop.title}',
                onPressed: () => setState(() => _stops.remove(stop)),
                icon: const Icon(Icons.close),
              ),
            ),
          Autocomplete<Place>(
            displayStringForOption: (_) => '',
            optionsBuilder: (value) =>
                places.where((place) => place.matches(value.text)).take(5),
            onSelected: (place) => _add(ItineraryStop(
              type: StopType.place,
              refId: place.id,
              title: place.fullName,
            )),
            optionsViewBuilder: (context, select, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                child: SizedBox(
                  width: 320,
                  child: ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final place in options)
                        ListTile(
                          title: Text(place.fullName),
                          onTap: () => select(place),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            fieldViewBuilder: (_, controller, focusNode, _) => TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: const InputDecoration(
                labelText: 'Aggiungi un luogo',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _suggest,
            icon: const Icon(Icons.lightbulb_outline),
            label: const Text('Consigli'),
          ),
          for (final suggestion in _suggestions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(suggestion.stop.title),
              subtitle: Text(suggestion.reason),
              trailing: IconButton(
                tooltip: 'Aggiungi ${suggestion.stop.title}',
                onPressed: () => _add(suggestion.stop),
                icon: const Icon(Icons.add_circle, color: AppColors.sea),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? 'Salvataggio…' : 'Salva programma'),
          ),
        ],
      ),
    );
  }
}
