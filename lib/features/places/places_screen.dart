import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/place.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/hub_image.dart';
import 'place_detail_screen.dart';

/// Elenco dei luoghi, con ricerca.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  String _query = '';
  bool _showHidden = false;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final hidden = catalog.hiddenIds;
    final places = catalog.places
        .where((place) => _query.trim().isEmpty || place.matches(_query))
        .where((place) => _showHidden || !hidden.contains(place.id))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Cerca un luogo o un comune',
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        if (hidden.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FilterChip(
                label: Text('Mostra nascosti (${hidden.length})'),
                selected: _showHidden,
                onSelected: (value) => setState(() => _showHidden = value),
              ),
            ),
          ),
        Expanded(
          child: places.isEmpty
              ? const Center(child: Text('Nessun luogo trovato.'))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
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
                  ),
                ),
        ),
      ],
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile(this.place, {required this.isHidden});

  final Place place;
  final bool isHidden;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PlaceDetailScreen(place: place),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: isHidden ? 0.35 : 1,
                child: HubImage(place.imageRef),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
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
                            fontWeight: FontWeight.w700),
                      ),
                      Text(
                        place.municipality,
                        style: const TextStyle(
                            color: AppColors.citrus, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
