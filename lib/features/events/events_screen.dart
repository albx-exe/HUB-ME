import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/event.dart';
import '../../models/interest.dart';
import '../../providers/catalog_provider.dart';
import 'event_detail_screen.dart';
import '../../widgets/decor.dart';

/// Eventi della provincia, con filtri per comune e interessi.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  static const _wholeProvince = 'Tutta la provincia';

  String? _municipality;
  final Set<Interest> _interests = {};

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final now = DateTime.now();

    Widget list({required bool past}) {
      final events = catalog.filterEvents(
        past: past,
        now: now,
        municipality: _municipality,
        interests: _interests,
      );
      if (events.isEmpty) {
        return const EmptyState(
          icon: Icons.event_busy,
          title: 'Nessun evento trovato',
          message: 'Prova un altro comune o togli qualche filtro.',
          satellites: [Icons.celebration, Icons.music_note],
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: events.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, index) => EventCard(event: events[index]),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: DropdownButtonFormField<String>(
              initialValue: _municipality ?? _wholeProvince,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Comune',
                prefixIcon: Icon(Icons.location_city),
              ),
              items: [
                for (final name in [
                  _wholeProvince,
                  ...catalog.eventMunicipalities,
                ])
                  DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged: (value) => setState(
                () => _municipality = value == _wholeProvince ? null : value,
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final interest in catalog.eventInterests)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(interest.label),
                      selected: _interests.contains(interest),
                      onSelected: (selected) => setState(
                        () => selected
                            ? _interests.add(interest)
                            : _interests.remove(interest),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'In programma'),
              Tab(text: 'Passati'),
            ],
          ),
          Expanded(
            child: TabBarView(children: [list(past: false), list(past: true)]),
          ),
        ],
      ),
    );
  }
}

class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final rating = event.averageRating;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => EventDetailScreen(event: event),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: AppColors.seaGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  formatDate(event.startDate).split(' ').take(2).join('\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${event.venue}, ${event.municipality}',
                      style: TextStyle(color: context.muted),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (event.isDemo) const DemoBadge(),
                        if (rating != null)
                          Text(
                            '★ ${rating.toStringAsFixed(1)} '
                            '(${event.reviews.length})',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dichiara che il contenuto è inventato per la dimostrazione.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.citrus,
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Text('Dimostrativo', style: TextStyle(fontSize: 12)),
  );
}
