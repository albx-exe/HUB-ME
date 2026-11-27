import 'package:latlong2/latlong.dart';
import 'package:hub_me/features/adventure/tourist_package_screen.dart';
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

  test('eventi: tradizioni reali, filtro comuni e Tindari', () async {
    final catalog = CatalogProvider(SeedDataService(bundle: DiskBundle()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final now = DateTime(2026, 12, 8);
    expect(catalog.filterEvents(past: false, now: now), hasLength(4));
    expect(
      catalog
          .filterEvents(past: false, now: now, municipality: 'Tindari')
          .single
          .seriesId,
      'madonna-tindari',
    );
    expect(
      catalog.eventMunicipalities,
      containsAll(['Messina', 'Taormina', 'Milazzo', 'Tindari']),
    );
    final vara = catalog.eventById('vara-2027')!;
    expect(catalog.previousEditions(vara, now).single.id, 'vara-2026');
    expect(catalog.events.every((e) => !e.isDemo && e.reviews.isEmpty), isTrue);
  });
  test('consigli e pacchetto turista', () async {
    final seed = SeedDataService(bundle: DiskBundle());
    final places = await seed.loadPlaces();
    final events = await seed.loadEvents();
    final suggestions = AdventureProvider.suggest(
      interests: {Interest.mare},
      places: places,
      events: events,
      current: const [],
      start: DateTime(2027, 8, 14),
      end: DateTime(2027, 8, 15),
      limit: 50,
    );
    expect(suggestions, isNotEmpty);
    expect(suggestions.map((s) => s.stop.refId), isNot(contains('vara-2027')));

    const faro = LatLng(38.266066, 15.645948);
    final tour = buildTour(
      places: places,
      interests: {Interest.mare},
      start: faro,
      stops: 3,
      maxKm: 30,
    );
    expect(tour, hasLength(3));
    expect(tour.first.id, 'torre-faro');
    expect(tour.map((p) => p.id).toSet().length, 3);
    // Raggio minimo: resta solo il posto di partenza.
    expect(
      buildTour(
        places: places,
        interests: {Interest.mare},
        start: faro,
        stops: 3,
        maxKm: 0.1,
      ),
      hasLength(1),
    );
  });
  testWidgets('eventi: edizioni passate delle feste', (tester) async {
    await startApp(tester, session);
    await tapText(tester, 'Eventi');
    await tapText(tester, 'Passati');
    expect(find.textContaining('Vara dell'), findsOneWidget);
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
    await tester.scrollUntilVisible(
      find.text('Orari simulati').first,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    final line = find.textContaining('min di viaggio').first;
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(find.byType(LineMapScreen), findsOneWidget);
    expect(find.textContaining('posizioni simulate'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('programma: consigli, salvataggio ed eliminazione', (
    tester,
  ) async {
    final notifications = FakeNotifications();
    await startApp(tester, session, notifications: notifications);
    await tapText(tester, 'Avventura');
    await tapText(tester, 'Nuovo programma');
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome del programma'),
      'Weekend',
    );
    await tapText(tester, 'Consigli');
    final add = find.byIcon(Icons.add_circle).first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Salva programma'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(tester, 'Salva programma');

    final saved = (await session.demoDatabase.fetchItineraries(
      session.user!.id,
    )).single;
    expect(saved.title, 'Weekend');
    expect(saved.stops.single.isSuggested, isTrue);
    expect(notifications.scheduled.keys, [saved.notificationId]);
    expect(find.textContaining('Ti avviseremo il'), findsOneWidget);
    expect(find.textContaining('0 di 1'), findsOneWidget);

    await tapText(tester, 'Weekend');
    // Spunta, anche dopo aver riletto dal database.
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      (await session.demoDatabase.fetchItineraries(session.user!.id))
          .single
          .doneCount,
      1,
    );
    await tester.tap(find.byTooltip('Elimina programma'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Elimina');
    expect(
      await session.demoDatabase.fetchItineraries(session.user!.id),
      isEmpty,
    );
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('il calendario è in italiano', (tester) async {
    await startApp(tester, session);
    await tapText(tester, 'Avventura');
    await tapText(tester, 'Nuovo programma');
    await tapText(tester, 'Cambia');
    expect(find.text('Salva'), findsOneWidget);
  });

  Itinerary adventure() => Itinerary(
    id: 'i1',
    ownerId: session.user!.id,
    title: 'Gita',
    startDate: DateTime(2027, 5, 1),
    endDate: DateTime(2027, 5, 2),
    notificationId: 5,
    stops: const [
      ItineraryStop(
        type: StopType.place,
        refId: 'a',
        title: 'Fatta A',
        isDone: true,
      ),
      ItineraryStop(type: StopType.place, refId: 'b', title: 'Tenuta B'),
      ItineraryStop(type: StopType.place, refId: 'c', title: 'Scartata C'),
    ],
  );

  testWidgets('ricordi: fatte, mancate tenute con la X e da rifare', (
    tester,
  ) async {
    final notifications = FakeNotifications();
    await session.demoDatabase.saveItinerary(adventure());
    await startApp(tester, session, notifications: notifications);
    await tapText(tester, 'Avventura');
    expect(notifications.scheduled, isNotEmpty);
    await tapText(tester, 'Gita');
    await tapText(tester, 'Concludi avventura');
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Tenuta B').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Salva ricordo');

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
    expect(find.text('Scartata C'), findsNothing);
    expect(notifications.scheduled, isEmpty);
    final memory = (await session.demoDatabase.fetchItineraries(
      session.user!.id,
    )).single;
    expect(memory.isMemory, isTrue);
    expect(memory.stops.map((stop) => stop.refId), ['a', 'b']);

    await tapText(tester, 'Rifai le tappe mancate');
    expect(find.text('Tenuta B'), findsOneWidget);
    expect(find.text('Fatta A'), findsNothing);
  });

  test('avventura terminata e senza promemoria da ricordo', () {
    final item = adventure();
    expect(item.isOverAt(DateTime(2027, 5, 2, 23)), isFalse);
    expect(item.isOverAt(DateTime(2027, 5, 3)), isTrue);
    expect(
      item
          .copyWith(completedAt: DateTime(2026))
          .canScheduleReminder(DateTime(2026)),
      isFalse,
    );
  });

  test('interessi: nomi unici, personali, privati e corrispondenze', () async {
    final names = Interest.values.map((item) => item.name);
    expect(names.toSet().length, names.length);
    for (final item in Interest.values) {
      if (item.parent != null) expect(names, contains(item.parent));
    }
    final elettronica = Interest.custom('ELETTRONICA')!;
    expect(elettronica.isCustom, isFalse); // già nel catalogo
    final custom = Interest.custom('  Antonello  da Messina ')!;
    expect(custom.label, 'Antonello da Messina');
    final json = {
      'i': Interest.listToJson([custom, elettronica]),
    };
    final reread = Interest.listFromJson(json, 'i');
    expect(reread, {custom, elettronica});
    expect(reread.firstWhere((i) => i.isCustom).label, 'Antonello da Messina');

    expect(
      Interest.matching(
        user: {elettronica, custom},
        topics: {Interest.informatica},
        text: 'Opere di Antonello da Messina',
      ),
      {elettronica, custom},
    );

    // Religione e testi liberi: sul telefono sì, nel database no.
    final faith = Interest.values.firstWhere(
      (item) => item.name == 'cristianesimo',
    );
    await session.saveInterests({Interest.mare, faith, custom});
    expect(session.user!.interests, contains(faith));
    expect(
      (await session.demoDatabase.fetchUser(session.user!.id))!.interests,
      {Interest.mare},
    );
  });

  testWidgets('interesse personale e tema scuro in tutte le schermate', (
    tester,
  ) async {
    // La coda del database creata in setUp appartiene all'orologio reale.
    session = SessionProvider(
      auth: AuthService(),
      database: JsonBinService(useEnvironment: false),
    );
    await startApp(tester, session);
    await tester.tap(find.byTooltip('Profilo'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Scuro');
    expect(
      Theme.of(tester.element(find.text('Aspetto'))).brightness,
      Brightness.dark,
    );
    await tester.ensureVisible(find.text('Modifica interessi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifica interessi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Uncinetto');
    await tester.pumpAndSettle();
    await tapText(tester, 'Aggiungi “Uncinetto”');
    await tapText(tester, 'Salva');
    expect(
      session.user!.interests.map((item) => item.label),
      contains('Uncinetto'),
    );
    await tapText(tester, 'Verifica servizi');
    expect(find.textContaining('dati solo sul telefono'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    for (final name in ['Eventi', 'Posti', 'Avventura', 'Feed']) {
      await tapText(tester, name);
    }
  });
}
