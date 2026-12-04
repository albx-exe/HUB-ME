import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/event.dart';
import '../../models/itinerary.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/points_service.dart';
import '../adventure/add_to_adventure.dart';
import '../rewards/check_in.dart';
import '../navigation/navigation_screen.dart';
import 'events_screen.dart';

/// Scheda di un evento, con recensioni di questa e delle edizioni precedenti.
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.event});

  final Event event;

  Future<void> _register(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null && uri.scheme == 'https') {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } on Exception {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Impossibile aprire il link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isPast = event.isPastAt(now);
    final url = event.registrationUrl;
    final editions = context.read<CatalogProvider>().previousEditions(
      event,
      now,
    );
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(event.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (event.isDemo)
            const Align(alignment: Alignment.centerLeft, child: DemoBadge()),
          const SizedBox(height: 8),
          Text(
            event.title,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(formatRange(event.startDate, event.endDate)),
          Text('${event.venue}, ${event.municipality}'),
          const SizedBox(height: 16),
          Text(event.description),
          const SizedBox(height: 20),
          if (!isPast && url != null) ...[
            FilledButton.icon(
              onPressed: () => _register(context, url),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Iscriviti'),
            ),
            const SizedBox(height: 8),
          ],
          if (isEventLive(event, now)) ...[
            _ParticipateButton(event: event),
            const SizedBox(height: 8),
          ],
          if (!isPast) ...[
            OutlinedButton.icon(
              onPressed: () => addToAdventure(
                context,
                ItineraryStop(
                  type: StopType.event,
                  refId: event.id,
                  title: event.title,
                ),
                suggestedDate: event.startDate,
              ),
              icon: const Icon(Icons.hiking),
              label: const Text('Aggiungi al programma'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => NavigationScreen(
                  title: event.venue,
                  destination: event.position,
                ),
              ),
            ),
            icon: const Icon(Icons.public),
            label: const Text('Come arrivare'),
          ),
          if (event.reviews.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Recensioni', style: text.titleLarge),
            for (final review in event.reviews) _ReviewTile(review),
          ],
          for (final edition in editions) ...[
            const SizedBox(height: 24),
            Text(
              'Edizione precedente: ${edition.title}',
              style: text.titleLarge,
            ),
            for (final review in edition.reviews) _ReviewTile(review),
          ],
        ],
      ),
    );
  }
}

/// "Partecipo": check-in GPS durante l'evento, vale 10 punti.
class _ParticipateButton extends StatefulWidget {
  const _ParticipateButton({required this.event});

  final Event event;

  @override
  State<_ParticipateButton> createState() => _ParticipateButtonState();
}

class _ParticipateButtonState extends State<_ParticipateButton> {
  bool _isChecking = false;

  @override
  Widget build(BuildContext context) {
    final done = context.select<SessionProvider, bool>(
      (s) => s.user?.eventCheckIns.containsKey(widget.event.id) ?? false,
    );
    return FilledButton.tonalIcon(
      onPressed: done || _isChecking
          ? null
          : () async {
              setState(() => _isChecking = true);
              await checkInEvent(context, widget.event);
              if (mounted) setState(() => _isChecking = false);
            },
      icon: Icon(done ? Icons.verified : Icons.where_to_vote_outlined),
      label: Text(
        done
            ? 'Partecipazione registrata'
            : _isChecking
            ? 'Verifico la posizione…'
            : 'Sono qui: partecipo '
                  '(+${PointsService.eventPoints} punti)',
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.review);

  final EventReview review;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          review.authorName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (review.isVerifiedParticipant)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified, size: 16, color: AppColors.sea),
              SizedBox(width: 4),
              Text(
                'Partecipante verificato',
                style: TextStyle(fontSize: 12, color: AppColors.sea),
              ),
            ],
          ),
      ],
    ),
    subtitle: Text(
      '${'★' * review.rating}${'☆' * (5 - review.rating)}\n'
      '${review.text}',
    ),
  );
}
