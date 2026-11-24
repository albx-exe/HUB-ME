import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hub_me/core/theme/app_theme.dart';
import 'package:hub_me/core/utils/format_utils.dart';
import 'package:hub_me/features/feed/post_card.dart';
import 'package:hub_me/features/navigation/navigation_screen.dart';
import 'package:hub_me/features/radar/radar_view.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/radar.dart';
import 'package:hub_me/providers/feed_provider.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_support.dart';

void main() {
  late JsonBinService database;
  late SessionProvider session;

  Future<void> signIn({bool sensors = false}) async {
    await session.signInAsGuest();
    await session.acceptPrivacy(allowSensors: sensors);
    await session.saveInterests({Interest.mare});
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = JsonBinService(useEnvironment: false);
    session = SessionProvider(auth: AuthService(), database: database);
  });

  testWidgets('feed: mi piace, commento e navigazione', (tester) async {
    await signIn();
    await startApp(tester, session);
    expect(find.byType(PostCard), findsWidgets);

    final first = find.byType(PostCard).first;
    Finder inFirst(String tooltip) => find.descendant(
        of: first, matching: find.byTooltip(tooltip));

    await tester.ensureVisible(inFirst('Mi piace'));
    await tester.pumpAndSettle();
    await tester.tap(inFirst('Mi piace'));
    await tester.pumpAndSettle();
    expect(inFirst('Togli mi piace'), findsOneWidget);
    expect((await database.fetchPosts()).single.likedBy, {session.user!.id});

    await tester.tap(inFirst('Commenti'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Che meraviglia');
    await tester.tap(find.byTooltip('Invia'));
    await tester.pumpAndSettle();
    expect(find.text('Che meraviglia'), findsOneWidget);
    expect((await database.fetchPosts()).single.comments.last.text,
        'Che meraviglia');
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();

    await tester.tap(inFirst('Naviga verso il luogo'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationScreen), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('nuovo post con luogo suggerito e hashtag', (tester) async {
    await signIn();
    await startApp(tester, session);
    await tester.tap(find.byTooltip('Nuovo post'));
    await tester.pumpAndSettle();

    final placeField = find.widgetWithText(TextField, 'Dove sei?');
    await tester.ensureVisible(placeField);
    await tester.enterText(placeField, 'Cairoli');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Piazza Cairoli, Messina').last);
    await tester.pumpAndSettle();

    final description = find.widgetWithText(TextField, 'Descrizione');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Granita sul mare');
    await tapText(tester, 'Suggerisci Hashtag con AI');
    expect(find.text('AI non disponibile: suggerimenti automatici'),
        findsOneWidget);
    await tapText(tester, '#granita');
    await tapText(tester, 'Pubblica');

    final saved = (await database.fetchPosts()).single;
    expect(saved.placeId, 'cairoli');
    expect(saved.hashtags, ['granita']);
    expect(saved.imageCredit, contains('Wikimedia'));
    expect(find.text('Granita sul mare'), findsOneWidget);
  });

  test('se il salvataggio fallisce il mi piace viene annullato', () async {
    final offline = JsonBinService(
      client: MockClient((_) async => throw http.ClientException('x')),
      config: const JsonBinConfig(
          accessKey: 'k',
          binIds: {'users': 'u', 'posts': 'p', 'itineraries': 'i'}),
    );
    final feed = FeedProvider(
        database: offline, seed: SeedDataService(bundle: DiskBundle()));
    await feed.load();
    expect(feed.posts, isNotEmpty);
    expect(feed.notice, isNotNull);
    await session.signInAsGuest();
    await expectLater(feed.toggleLike(feed.posts.first, session.user!),
        throwsA(isA<JsonBinException>()));
    expect(feed.posts.first.likedBy, isEmpty);
  });

  testWidgets('radar: senza consenso non parte e lo chiede',
      (tester) async {
    await signIn();
    await startApp(tester, session);
    await tapText(tester, 'Radar');
    expect(find.text('Attiva il radar'), findsOneWidget);
    await tapText(tester, 'Attiva il radar');
    await tapText(tester, 'Non ora');
    expect(session.sensorsAllowed, isFalse);
  });

  testWidgets('mirino: mostra solo ciò che sta davanti', (tester) async {
    tester.view.physicalSize = const Size(360, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    RadarReading reading(String title, double angle) => RadarReading(
          target: RadarTarget(
            id: title,
            type: RadarTargetType.place,
            title: title,
            position: const LatLng(38, 15),
          ),
          distanceMeters: 500,
          bearing: angle % 360,
          relativeAngle: angle,
        );
    RadarReading? tapped;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: RadarSightView(
          state: RadarState(heading: 92, pitch: 88, readings: [
            for (var i = 0; i < 9; i++) reading('Davanti $i', i * 3.0),
            reading('Dietro', 170),
          ]),
          rangeMeters: 5000,
          onTap: (value) => tapped = value,
        ),
      ),
    ));
    expect(find.text('92° E'), findsOneWidget);
    expect(find.textContaining('Davanti 0'), findsOneWidget);
    expect(find.textContaining('Davanti 8'), findsNothing); // massimo 6
    expect(find.textContaining('Dietro'), findsNothing);
    await tester.tap(find.textContaining('Davanti 0'));
    expect(tapped?.target.id, 'Davanti 0');
  });

  test('formati', () {
    expect(formatDistance(347), '350 m');
    expect(formatDistance(2400), '2,4 km');
    expect(cardinal(359), 'N');
    expect(cardinal(226), 'SO');
    final now = DateTime(2026, 12, 8, 12);
    expect(formatAge(now.subtract(const Duration(hours: 3)), now), '3 h');
  });
}
