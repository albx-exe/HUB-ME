import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/territory.dart';
import '../../core/theme/app_theme.dart';
import '../../models/place.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/hub_image.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_map.dart';
import 'add_place_screen.dart';
import 'place_detail_screen.dart';

/// Luoghi di tutta la provincia: elenco o mappa, filtri per comune e tipo.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  String _query = '';
  String? _area;
  String? _category;
  bool _showHidden = false;
  bool _onMap = false;

  void _open(Place place) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          PlaceDetailScreen(place: place, heroTag: placeHeroTag(place)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final hidden = catalog.hiddenIds;
    final places = catalog.places
        .where((place) => _query.trim().isEmpty || place.matches(_query))
        .where(
          (place) =>
              _area == null ||
              inArea(
                _area!,
                municipality: place.municipality,
                text: place.name,
              ),
        )
        .where((place) => _category == null || place.category == _category)
        .where((place) => _showHidden || !hidden.contains(place.id))
        .toList();
    final categories = {for (final place in catalog.places) place.category};

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-place',
        backgroundColor: AppColors.violet,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const AddPlaceScreen()),
        ),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Aggiungi posto'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      hintText: 'Cerca in tutta la provincia',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: _onMap ? 'Vedi elenco' : 'Vedi mappa',
                  onPressed: () => setState(() => _onMap = !_onMap),
                  icon: Icon(_onMap ? Icons.grid_view : Icons.map_outlined),
                ),
              ],
            ),
          ),
          _ChipRow(
            children: [
              ChoiceChip(
                label: const Text('Tutta la provincia'),
                selected: _area == null,
                onSelected: (_) => setState(() => _area = null),
              ),
              for (final area in provinceAreas)
                ChoiceChip(
                  label: Text(area),
                  selected: _area == area,
                  onSelected: (_) =>
                      setState(() => _area = _area == area ? null : area),
                ),
            ],
          ),
          _ChipRow(
            children: [
              // Appena c'è un luogo nascosto il filtro va in prima posizione,
              // così si ritrova subito.
              if (hidden.isNotEmpty)
                FilterChip(
                  key: const ValueKey('hidden-filter'),
                  avatar: const Icon(Icons.visibility_off_outlined, size: 16),
                  label: Text('Nascosti (${hidden.length})'),
                  selected: _showHidden,
                  onSelected: (value) => setState(() => _showHidden = value),
                ),
              for (final (key, (label, icon)) in placeCategories.entries.map(
                (entry) => (entry.key, entry.value),
              ))
                if (categories.contains(key))
                  FilterChip(
                    avatar: Icon(icon, size: 16),
                    label: Text(label),
                    selected: _category == key,
                    onSelected: (_) => setState(
                      () => _category = _category == key ? null : key,
                    ),
                  ),
            ],
          ),
          Expanded(
            child: places.isEmpty
                ? const EmptyState(
                    icon: Icons.travel_explore,
                    title: 'Nessun luogo con questi filtri',
                    message: 'Prova un altro comune o un’altra categoria.',
                    satellites: [Icons.castle_outlined, Icons.beach_access],
                  )
                : _onMap
                ? _PlacesMap(places: places, onOpen: _open)
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.82,
                        ),
                    itemCount: places.length,
                    itemBuilder: (_, index) => _PlaceTile(
                      places[index],
                      isHidden: hidden.contains(places[index].id),
                      onOpen: _open,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final chip in children)
          Padding(padding: const EdgeInsets.only(right: 8), child: chip),
      ],
    ),
  );
}

/// Mappa con un segnaposto per ogni luogo, come nelle app di localizzazione.
class _PlacesMap extends StatelessWidget {
  const _PlacesMap({required this.places, required this.onOpen});

  final List<Place> places;
  final ValueChanged<Place> onOpen;

  @override
  Widget build(BuildContext context) => HubMap(
    center: AppConstants.messinaCenter,
    zoom: 9,
    fitTo: places.length > 1
        ? places.map((place) => place.position).toList()
        : const [],
    markers: [
      for (final place in places)
        Marker(
          point: place.position,
          width: 34,
          height: 34,
          child: Semantics(
            button: true,
            label: place.fullName,
            child: GestureDetector(
              onTap: () => onOpen(place),
              child: MapDot(
                icon: categoryIcon(place.category),
                color: place.addedBy == null
                    ? AppColors.strait
                    : AppColors.violet,
                size: 34,
              ),
            ),
          ),
        ),
    ],
  );
}

/// Tag Hero dell'immagine di un luogo nella sezione Posti.
String placeHeroTag(Place place) => 'place-${place.id}';

class _PlaceTile extends StatelessWidget {
  const _PlaceTile(this.place, {required this.isHidden, required this.onOpen});

  final Place place;
  final bool isHidden;
  final ValueChanged<Place> onOpen;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      boxShadow: softShadow(context),
    ),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(place),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: isHidden ? 0.35 : 1,
              child: Hero(
                tag: placeHeroTag(place),
                child: place.imageRef == null
                    ? DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: AppColors.seaGradient,
                        ),
                        child: Icon(
                          categoryIcon(place.category),
                          size: 56,
                          color: Colors.white54,
                        ),
                      )
                    : HubImage(place.imageRef),
              ),
            ),
            const PhotoScrim(),
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: HubPill(
                  label: placeCategories[place.category]?.$1 ?? 'Altro',
                  icon: categoryIcon(place.category),
                  onPhoto: true,
                  dense: true,
                ),
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: isHidden
                    ? 'Mostra ${place.name}'
                    : 'Nascondi ${place.name}',
                style: IconButton.styleFrom(backgroundColor: Colors.black45),
                onPressed: () =>
                    context.read<CatalogProvider>().toggleHidden(place.id),
                icon: Icon(
                  isHidden ? Icons.visibility : Icons.visibility_off_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      place.municipality,
                      style: const TextStyle(
                        color: AppColors.violetLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
