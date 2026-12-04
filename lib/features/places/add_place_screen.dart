import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/territory.dart';
import '../../core/theme/app_theme.dart';
import '../../models/place.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/place_search_service.dart';
import '../../widgets/hub_map.dart';

/// Aggiunge un negozio, un'attività o un edificio cercandolo su OpenStreetMap.
class AddPlaceScreen extends StatefulWidget {
  const AddPlaceScreen({super.key, this.search});

  /// Sostituibile nei test.
  final PlaceSearchService? search;

  @override
  State<AddPlaceScreen> createState() => _AddPlaceScreenState();
}

class _AddPlaceScreenState extends State<AddPlaceScreen> {
  late final _search = widget.search ?? PlaceSearchService();
  final _query = TextEditingController();
  final _note = TextEditingController();
  List<FoundPlace> _results = [];
  FoundPlace? _chosen;
  bool _isSearching = false;
  bool _searched = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _query.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _chosen = null;
    });
    final results = await _search.search(_query.text);
    if (!mounted) return;
    setState(() {
      _results = results;
      _isSearching = false;
      _searched = true;
    });
  }

  Future<void> _save() async {
    final found = _chosen;
    final user = context.read<SessionProvider>().user;
    if (found == null || user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      await context.read<CatalogProvider>().addPlace(
        Place(
          id: 'u-${const Uuid().v4()}',
          name: found.name,
          municipality: found.municipality,
          overview: _note.text.trim().isEmpty
              ? 'Aggiunto dalla community.'
              : _note.text.trim(),
          position: found.position,
          address: found.address,
          category: found.category,
          addedBy: user.id,
          aliases: [found.municipality],
        ),
      );
      messenger.showSnackBar(
        SnackBar(content: Text('“${found.name}” aggiunto.')),
      );
      navigator.pop();
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen;
    return Scaffold(
      appBar: AppBar(title: const Text('Aggiungi un posto')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _run(),
            decoration: InputDecoration(
              labelText: 'Nome del posto',
              hintText: 'Es. Pasticceria, castello, libreria…',
              suffixIcon: IconButton(
                tooltip: 'Cerca',
                onPressed: _isSearching ? null : _run,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Ricerca su OpenStreetMap, solo in provincia di Messina.',
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
          const SizedBox(height: 12),
          if (_isSearching) const LinearProgressIndicator(),
          if (_searched && !_isSearching && _results.isEmpty)
            const Text('Nessun risultato: prova con un nome più preciso.'),
          for (final result in _results)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: identical(result, chosen)
                      ? AppColors.violet
                      : context.outline,
                  width: identical(result, chosen) ? 2 : 1,
                ),
              ),
              child: ListTile(
                leading: IconBubble(categoryIcon(result.category)),
                title: Text(result.name),
                subtitle: Text(
                  [
                    if (result.address.isNotEmpty) result.address,
                    result.municipality,
                  ].join(', '),
                ),
                onTap: () => setState(() => _chosen = result),
              ),
            ),
          if (chosen != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                height: 200,
                child: HubMap(
                  key: ValueKey(chosen),
                  center: chosen.position,
                  zoom: 17,
                  markers: [
                    Marker(
                      point: chosen.position,
                      width: 40,
                      height: 40,
                      child: MapDot(
                        icon: categoryIcon(chosen.category),
                        color: AppColors.violet,
                        size: 40,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descrizione (facoltativa)',
                alignLabelWithHint: true,
              ),
            ),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_isSaving ? 'Salvataggio…' : 'Aggiungi a Hub-ME'),
            ),
          ],
        ],
      ),
    );
  }
}
