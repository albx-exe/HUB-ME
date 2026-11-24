import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/features/navigation/line_map_screen.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/itinerary.dart';
import 'package:hub_me/providers/adventure_provider.dart';
import 'package:hub_me/providers/catalog_provider.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_support.dart';

void main() {
  late JsonBinService database;
  late SessionProvider session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = JsonBinService(useEnvironment: false);
    session = SessionProvider(auth: AuthService(), database: database);
    await session.signInAsGuest();
    await session.acceptPrivacy(allowSensors: false);
    await session.saveInterests({Interest.mare, Interest.gastronomia});
  });

  test('eventi: filtri per comune, interessi ed edizioni', () async {
    final catalog = CatalogProvider(SeedDataService(bundle: DiskBundle()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final now = DateTime(2026, 12, 8);
    final all = catalog.filterEvents(past: false, now: now);
    expect(all.length, 4);
    expect(
        catalog
            .filterEvents(past: false, now: now, municipality: 'Taormina')
            .single
            .id,
        'demo-concerto');
    expect(
        catalog
            .filterEvents(
                past: false, now: now, interests: {Interest.informatica})
            .single
            .id,
        'demo-hack');
    final market = catalog.eventById('demo-mercatino-2026')!;
    expect(catalog.previousEditions(market, now).single.reviews, isNotEmpty);
  });

  test('consigli: interessi, date e niente doppioni', () async {
    final seed = SeedDataService(bundle: DiskBundle());
    final places = await seed.loadPlaces();
    final events = await seed.loadEvents();
    List<String> ids(DateTime start, DateTime end, List<ItineraryStop> used) =>
        AdventureProvider.suggest(
          interests: {Interest.mare, Interest.gastronomia},
          places: places,
          events: events,
          current: used,
          start: start,
          end: end,
          limit: 50,
        ).map((item) => item.stop.refId).toList();

    final inside = ids(DateTime(2026, 12, 19), DateTime(2026, 12, 20), []);
    expect(inside, contains('demo-mercatino-2026'));
    expect(inside.first, 'ganzirri'); // due interessi in comune
    expect(inside, isNot(contains('demo-hack')));
    expect(ids(DateTime(2026, 12, 22), DateTime(2026, 12, 23), []),
        isNot(contains('demo-mercatino-2026')));
    const used = ItineraryStop(
        type: StopType.place, refId: 'ganzirri', title: 'Ganzirri');
    expect(ids(DateTime(2026, 12, 19), DateTime(2026, 12, 20), [used]),
        isNot(contains('ganzirri')));
  });

  testWidgets('eventi: passati con recensioni verificate', (tester) async {
    await startApp(tester, session);
    await tapText(tester, 'Eventi');
    expect(find.text('Tutta la provincia'), findsOneWidget);
    await tapText(tester, 'Passati');
    await tapText(tester, 'Mercatino dei Sapori 2025');
    expect(find.text('Partecipante verificato'), findsOneWidget);
    expect(find.text('Iscriviti'), findsNothing);
  });

  testWidgets('posto: sintesi, bus ATM e mappa della linea', (tester) async {
    await startApp(tester, session);
    await tapText(tester, 'Posti');
    await tester.enterText(find.byType(TextField), 'caravaggio');
    await tester.pumpAndSettle();
    await tapText(tester, 'Museo Regionale (MuMe)');
    expect(find.text('Sintesi della Community'), findsOneWidget);
    expect(find.textContaining('Nessuna opinione'), findsOneWidget);

    await tapText(tester, 'Come arrivare');
    await tapText(tester, 'Autobus ATM');
    expect(find.textContaining('Fermata più vicina'), findsOneWidget);
    expect(find.textContaining('posizione demo'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Orari simulati').first, 100,
        scrollable: find.byType(Scrollable).last);
    final line = find.textContaining('durata').first;
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(find.byType(LineMapScreen), findsOneWidget);
    expect(find.textContaining('posizioni simulate'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('programma: consigli, salvataggio ed eliminazione',
      (tester) async {
    final notifications = FakeNotifications();
    await startApp(tester, session, notifications: notifications);
    await tapText(tester, 'Avventura');
    await tapText(tester, 'Nuovo programma');
    await tester.enterText(
        find.widgetWithText(TextField, 'Nome del programma'), 'Weekend');
    await tapText(tester, 'Consigli');
    final add = find.byIcon(Icons.add_circle).first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Salva programma'), 200,
        scrollable: find.byType(Scrollable).first);
    await tapText(tester, 'Salva programma');

    final saved =
        (await database.fetchItineraries(session.user!.id)).single;
    expect(saved.title, 'Weekend');
    expect(saved.stops.single.isSuggested, isTrue);
    expect(notifications.scheduled.keys, [saved.notificationId]);
    expect(find.textContaining('Ti avviseremo il'), findsOneWidget);
    expect(find.textContaining('1 tappa'), findsOneWidget);

    await tapText(tester, 'Weekend');
    await tester.tap(find.byTooltip('Elimina programma'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Elimina');
    expect(await database.fetchItineraries(session.user!.id), isEmpty);
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('il calendario è in italiano', (tester) async {
    await startApp(tester, session);
    await tapText(tester, 'Avventura');
    await tapText(tester, 'Nuovo programma');
    await tapText(tester, 'Cambia');
    expect(find.text('Salva'), findsOneWidget);
  });
}
