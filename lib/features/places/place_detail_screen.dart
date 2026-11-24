import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/itinerary.dart';
import '../../models/place.dart';
import '../../providers/feed_provider.dart';
import '../../services/groq_service.dart';
import '../../widgets/hub_image.dart';
import '../adventure/add_to_adventure.dart';
import '../navigation/navigation_screen.dart';

/// Scheda di un luogo: panoramica e "Sintesi della Community".
class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({super.key, required this.place});

  final Place place;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  late Future<AiResult<String>> _summary = _summarize();

  Place get place => widget.place;

  Future<AiResult<String>> _summarize() async {
    final feed = context.read<FeedProvider>();
    final groq = context.read<GroqService>();
    // Aprendo la scheda senza passare dal feed, i post vanno ancora letti.
    if (feed.posts.isEmpty) {
      await Future<void>.value(); // non notificare durante la costruzione
      await feed.load();
    }
    return groq.summarizeOpinions(
      placeName: place.fullName,
      posts: feed.postsOfPlace(place.id).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final credit = place.imageCredit;
    return Scaffold(
      appBar: AppBar(title: Text(place.name)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          AspectRatio(aspectRatio: 1.4, child: HubImage(place.imageRef)),
          if (credit != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(credit,
                  style:
                      const TextStyle(fontSize: 11, color: AppColors.muted)),
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(place.name,
                    style: text.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
                Text('${place.address}, ${place.municipality}',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 16),
                Text(place.overview, style: text.bodyLarge),
                const SizedBox(height: 20),
                _SummaryBox(
                  summary: _summary,
                  onRefresh: () => setState(() => _summary = _summarize()),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => NavigationScreen(
                        title: place.name,
                        destination: place.position,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.public),
                  label: const Text('Come arrivare'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => addToAdventure(
                    context,
                    ItineraryStop(
                      type: StopType.place,
                      refId: place.id,
                      title: place.fullName,
                    ),
                  ),
                  icon: const Icon(Icons.hiking),
                  label: const Text('Aggiungi al programma'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({required this.summary, required this.onRefresh});

  final Future<AiResult<String>> summary;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.sea.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: FutureBuilder(
          future: summary,
          builder: (context, snapshot) {
            final result = snapshot.data;
            final isDone = snapshot.connectionState == ConnectionState.done;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.strait),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Sintesi della Community',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    IconButton(
                      tooltip: 'Aggiorna sintesi',
                      onPressed: isDone ? onRefresh : null,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (!isDone)
                  const LinearProgressIndicator()
                else if (result != null) ...[
                  Text(result.value),
                  if (result.isAi) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Generata dall’AI dai post degli utenti: può sbagliare.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ] else
                  const Text('Sintesi non disponibile.'),
              ],
            );
          },
        ),
      );
}
