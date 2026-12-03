import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/itinerary.dart';
import '../../models/place.dart';
import '../../providers/feed_provider.dart';
import '../../services/groq_service.dart';
import '../../widgets/hub_image.dart';
import '../../widgets/audio_guide_player.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_map.dart';
import '../../core/constants/territory.dart';
import '../../providers/session_provider.dart';
import '../../services/location_service.dart';
import '../../services/rewards_service.dart';
import '../rewards/rewards_screen.dart';

import 'package:flutter_map/flutter_map.dart';

import '../adventure/add_to_adventure.dart';
import '../navigation/navigation_screen.dart';

/// Scheda di un luogo: panoramica e "Sintesi della Community".
class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({super.key, required this.place, this.heroTag});

  final Place place;

  /// Tag dell'immagine nella schermata di partenza, per l'animazione Hero.
  final String? heroTag;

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
    final (categoryLabel, categoryIconData) =
        placeCategories[place.category] ?? placeCategories['altro']!;
    final visited = context.select<SessionProvider, bool>(
      (s) => s.user?.visits.containsKey(place.id) ?? false,
    );
    final pick = place.localPick;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 300,
            foregroundColor: Colors.white,
            backgroundColor: context.decorative
                ? AppColors.deepSea
                : Theme.of(context).colorScheme.surface,
            title: Text(place.name),
            flexibleSpace: FlexibleSpaceBar(
              background: _PlaceHero(place: place, heroTag: widget.heroTag),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (credit != null)
                    Text(
                      credit,
                      style: TextStyle(fontSize: 11, color: context.muted),
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      HubPill(label: categoryLabel, icon: categoryIconData),
                      HubPill(
                        label: place.municipality,
                        icon: Icons.location_on_outlined,
                        color: AppColors.cyan,
                      ),
                      if (pick != null)
                        HubPill(
                          label: 'Scelto dai Messinesi',
                          icon: Icons.favorite,
                          color: context.warm,
                        ),
                      if (visited)
                        HubPill(
                          label: 'Visitato · premio',
                          icon: Icons.emoji_events,
                          color: context.warm,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    place.name,
                    style: text.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    [
                      if (place.address.isNotEmpty) place.address,
                      place.municipality,
                    ].join(', '),
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 16),
                  Text(place.overview, style: text.bodyLarge),
                  if (pick != null) ...[
                    const SizedBox(height: 16),
                    _LocalTip(tip: pick.tip),
                  ],
                  const SizedBox(height: 20),
                  AudioGuideCard(guide: place.guide, title: place.name),
                  const SizedBox(height: 20),
                  _SummaryBox(
                    summary: _summary,
                    onRefresh: () => setState(() => _summary = _summarize()),
                  ),
                  const SizedBox(height: 20),
                  _PlaceMapCard(place: place),
                  const SizedBox(height: 12),
                  _CheckInCard(place: place),
                  const SizedBox(height: 12),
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
          ),
        ],
      ),
    );
  }
}

/// Foto grande con bordo a onda e velo scuro per il titolo.
class _PlaceHero extends StatelessWidget {
  const _PlaceHero({required this.place, this.heroTag});

  final Place place;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final image = place.imageRef == null
        ? DecoratedBox(
            decoration: const BoxDecoration(gradient: AppColors.seaGradient),
            child: Icon(
              categoryIcon(place.category),
              size: 80,
              color: Colors.white54,
            ),
          )
        : HubImage(place.imageRef);
    final tag = heroTag;
    final photo = Stack(
      fit: StackFit.expand,
      children: [
        if (tag == null) image else Hero(tag: tag, child: image),
        const PhotoScrim(),
      ],
    );
    return context.decorative
        ? ClipPath(clipper: const WaveClipper(depth: 24), child: photo)
        : photo;
  }
}

/// Il consiglio dei messinesi, in evidenza.
class _LocalTip extends StatelessWidget {
  const _LocalTip({required this.tip});

  final String tip;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.decorative
          ? AppColors.amber.withValues(alpha: context.isDark ? 0.14 : 0.18)
          : null,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: context.decorative
            ? AppColors.amber.withValues(alpha: 0.5)
            : context.ink,
        width: context.decorative ? 1 : 2,
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.format_quote_rounded, color: context.warm, size: 28),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Il consiglio dei messinesi',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: context.warm,
                ),
              ),
              const SizedBox(height: 4),
              Text(tip, style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
          ),
        ),
      ],
    ),
  );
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
                Icon(Icons.auto_awesome, color: context.accent),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Sintesi della Community',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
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
                Text(
                  'Generata dall’AI dai post degli utenti: può sbagliare.',
                  style: TextStyle(fontSize: 12, color: context.muted),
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

/// Posizione puntuale del luogo su una piccola mappa.
class _PlaceMapCard extends StatelessWidget {
  const _PlaceMapCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: SizedBox(
      height: 170,
      child: IgnorePointer(
        child: HubMap(
          center: place.position,
          zoom: 16,
          markers: [
            Marker(
              point: place.position,
              width: 40,
              height: 40,
              child: MapDot(
                icon: categoryIcon(place.category),
                color: AppColors.citrus,
                size: 40,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Sono qui": il GPS verifica la visita, che vale per i premi.
class _CheckInCard extends StatefulWidget {
  const _CheckInCard({required this.place});

  final Place place;

  @override
  State<_CheckInCard> createState() => _CheckInCardState();
}

class _CheckInCardState extends State<_CheckInCard> {
  bool _isChecking = false;

  Future<void> _checkIn() async {
    final session = context.read<SessionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isChecking = true);
    final position = await LocationService().currentPosition(
      privacyConsent: session.sensorsAllowed,
      fresh: true,
    );
    if (!mounted) return;
    setState(() => _isChecking = false);
    if (position == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Serve la posizione: attiva il GPS e il consenso '
            'ai sensori nel profilo.',
          ),
        ),
      );
      return;
    }
    if (!RewardsService.isNear(position, widget.place.position)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Sembri lontano da qui: avvicinati e riprova.'),
        ),
      );
      return;
    }
    await session.recordVisit(widget.place.id);
    messenger.showSnackBar(
      const SnackBar(content: Text('Visita registrata! Guarda i tuoi premi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visitedAt = context.select<SessionProvider, DateTime?>(
      (s) => s.user?.visits[widget.place.id],
    );
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: IconBubble(
          visitedAt == null ? Icons.where_to_vote_outlined : Icons.verified,
          color: AppColors.citrus,
        ),
        title: Text(visitedAt == null ? 'Sei qui?' : 'Visitato'),
        subtitle: Text(
          visitedAt == null
              ? 'Registra la visita e accumula premi'
              : 'Il ${visitedAt.day}/${visitedAt.month}/${visitedAt.year}',
        ),
        trailing: visitedAt == null
            ? FilledButton(
                onPressed: _isChecking ? null : _checkIn,
                child: Text(_isChecking ? '…' : 'Sono qui'),
              )
            : TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const RewardsScreen(),
                  ),
                ),
                child: const Text('Premi'),
              ),
      ),
    );
  }
}
