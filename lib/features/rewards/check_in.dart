import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/event.dart';
import '../../models/itinerary.dart';
import '../../models/place.dart';
import '../../providers/adventure_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/location_service.dart';
import '../../services/points_service.dart';
import '../../services/rewards_service.dart';

/// Avventura in programma che contiene la tappa [refId]; null se nessuna.
Itinerary? activeAdventureWith(AdventureProvider adventure, String refId) =>
    adventure.itineraries
        .where((item) => item.stops.any((stop) => stop.refId == refId))
        .firstOrNull;

/// Vero se l'evento è in corso: dal giorno di inizio a fine giornata
/// dell'ultimo giorno.
bool isEventLive(Event event, DateTime now) {
  final start = DateTime(
    event.startDate.year,
    event.startDate.month,
    event.startDate.day,
  );
  final end = DateTime(
    event.endDate.year,
    event.endDate.month,
    event.endDate.day,
    23,
    59,
    59,
  );
  return !now.isBefore(start) && !now.isAfter(end);
}

/// Legge il GPS e controlla di essere entro 150 m da [target]. Mostra il
/// messaggio d'errore e restituisce falso se non si può verificare.
Future<bool> _verifyPosition(BuildContext context, LatLng target) async {
  final session = context.read<SessionProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final position = await LocationService().currentPosition(
    privacyConsent: session.sensorsAllowed,
    fresh: true,
  );
  if (position == null) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Serve la posizione: attiva il GPS e il consenso ai sensori nel '
          'profilo.',
        ),
      ),
    );
    return false;
  }
  if (!RewardsService.isNear(position, target)) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Sembri lontano da qui: avvicinati e riprova.'),
      ),
    );
    return false;
  }
  return true;
}

String _pointsMessage(int before, int after, String done) {
  final gained = after - before;
  if (gained > 0) return '$done +$gained punti!';
  if (after >= PointsService.maxPoints) {
    return '$done Hai già il massimo di ${PointsService.maxPoints} punti.';
  }
  return done;
}

/// "Sono qui" in un posto: registra la visita. Se il posto è una tappa di
/// un'avventura in programma la spunta e vale 5 punti.
Future<void> checkInPlace(BuildContext context, Place place) async {
  final session = context.read<SessionProvider>();
  final adventure = context.read<AdventureProvider>();
  final messenger = ScaffoldMessenger.of(context);
  if (!await _verifyPosition(context, place.position)) return;
  final itinerary = activeAdventureWith(adventure, place.id);
  final before = PointsService.earned(session.user!);
  await session.recordVisit(place.id, fromAdventure: itinerary != null);
  if (itinerary != null) {
    try {
      await adventure.setDone(itinerary.id, place.id, true);
    } on JsonBinException {
      // La visita è comunque registrata; la spunta si rifà a mano.
    }
  }
  final after = PointsService.earned(session.user!);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        _pointsMessage(
          before,
          after,
          itinerary == null
              ? 'Visita registrata. Aggiungi il posto al Programma Avventura '
                    'per guadagnare punti.'
              : 'Tappa “${itinerary.title}” verificata.',
        ),
      ),
    ),
  );
}

/// "Partecipo": vale 10 punti se sei al luogo dell'evento mentre è in corso.
Future<void> checkInEvent(BuildContext context, Event event) async {
  final session = context.read<SessionProvider>();
  final adventure = context.read<AdventureProvider>();
  final messenger = ScaffoldMessenger.of(context);
  if (!isEventLive(event, DateTime.now())) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'La partecipazione si registra mentre l’evento è in corso.',
        ),
      ),
    );
    return;
  }
  if (!await _verifyPosition(context, event.position)) return;
  final before = PointsService.earned(session.user!);
  await session.checkInEvent(event.id);
  final itinerary = activeAdventureWith(adventure, event.id);
  if (itinerary != null) {
    try {
      await adventure.setDone(itinerary.id, event.id, true);
    } on JsonBinException {
      // La partecipazione resta registrata.
    }
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        _pointsMessage(
          before,
          PointsService.earned(session.user!),
          'Partecipazione registrata.',
        ),
      ),
    ),
  );
}
