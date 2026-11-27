import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/itinerary.dart';
import '../../providers/adventure_provider.dart';
import '../rewards/rewards_screen.dart';
import 'adventure_detail_screen.dart';
import 'tourist_package_screen.dart';
import 'itinerary_editor_screen.dart';

/// "Programma Avventura": itinerari in programma e Ricordi.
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

  @override
  Widget build(BuildContext context) {
    final adventure = context.watch<AdventureProvider>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.citrus,
          foregroundColor: Colors.white,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const ItineraryEditorScreen(),
            ),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Nuovo programma'),
        ),
        body: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'In programma'),
                Tab(text: 'Ricordi'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _list(
                    adventure,
                    adventure.itineraries,
                    'Crea il tuo primo itinerario: ti avviseremo 2 giorni '
                    'prima della partenza.',
                  ),
                  _list(
                    adventure,
                    adventure.memories,
                    'Le avventure concluse appariranno qui.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(
    AdventureProvider adventure,
    List<Itinerary> items,
    String empty,
  ) {
    final error = adventure.error;
    return RefreshIndicator(
      onRefresh: adventure.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const _QuickActions(),
          const SizedBox(height: 14),
          if (error != null)
            Text(error, style: TextStyle(color: context.alert)),
          if (adventure.isLoading && items.isEmpty)
            const LinearProgressIndicator()
          else if (items.isEmpty && error == null)
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Text(empty, textAlign: TextAlign.center),
            ),
          for (final itinerary in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _AdventureCard(itinerary),
            ),
        ],
      ),
    );
  }
}

class _AdventureCard extends StatelessWidget {
  const _AdventureCard(this.itinerary);

  final Itinerary itinerary;

  @override
  Widget build(BuildContext context) {
    final total = itinerary.stops.length;
    final done = itinerary.doneCount;
    final isOver = !itinerary.isMemory && itinerary.isOverAt(DateTime.now());
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => AdventureDetailScreen(id: itinerary.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(gradient: AppColors.seaGradient),
              child: Row(
                children: [
                  Icon(
                    itinerary.isMemory ? Icons.photo_album : Icons.hiking,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      itinerary.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatRange(itinerary.startDate, itinerary.endDate)),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    color: AppColors.citrus,
                    borderRadius: BorderRadius.circular(8),
                    minHeight: 8,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$done di $total ${total == 1 ? 'tappa fatta' : 'tappe fatte'}',
                    style: TextStyle(color: context.muted),
                  ),
                  if (isOver)
                    Text(
                      'Terminata: conservala nei Ricordi',
                      style: TextStyle(
                        color: context.alert,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pacchetto Turista e Premi, in evidenza in cima alla sezione.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String subtitle, Widget screen) =>
        Expanded(
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBubble(icon, color: AppColors.citrus),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        tile(
          Icons.route,
          'Pacchetto Turista',
          'Un percorso al volo',
          const TouristPackageScreen(),
        ),
        const SizedBox(width: 12),
        tile(
          Icons.workspace_premium,
          'Premi',
          'Visite e sconti',
          const RewardsScreen(),
        ),
      ],
    );
  }
}
