import 'dart:convert';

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
import 'package:hub_me/models/post.dart';
import 'package:hub_me/models/user_account.dart';
import 'package:hub_me/providers/feed_provider.dart';
import 'package:hub_me/widgets/rating_heart.dart';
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
    await session.demoDatabase.addPost(
      Post(
        id: 'p1',
        authorId: 'altro',
        authorName: 'Altro utente',
        imageRef: 'card:mare',
        description: 'Tramonto sullo Stretto',
        createdAt: DateTime(2026, 11, 26),
        placeName: 'Torre Faro, Messina',
        position: const LatLng(38.266, 15.646),
        extraMedia: const [PostMedia('card:tramonto')],
      ),
    );
    await startApp(tester, session);
    await scrollFeedTo(tester, find.byType(PostCard));
    expect(find.byType(PostCard), findsWidgets);

    final first = find.byType(PostCard).first;
    Finder inFirst(String tooltip) =>
        find.descendant(of: first, matching: find.byTooltip(tooltip));

    // Gradimento: tieni premuto sul cuore e scorri di due passi a destra.
    final heart = find.descendant(
      of: first,
      matching: find.byType(RatingHeart),
    );
    await tester.ensureVisible(heart);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(heart));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final demo = session.demoDatabase;
    expect((await demo.fetchPosts()).single.ratings, {session.user!.id: 5});
    expect(await database.fetchPosts(), isEmpty); // niente nei dati ufficiali

    await tester.tap(inFirst('Commenti'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Che meraviglia');
    await tester.tap(find.byTooltip('Invia'));
    await tester.pumpAndSettle();
    expect(find.text('Che meraviglia'), findsOneWidget);
    expect(
      (await demo.fetchPosts()).single.comments.last.text,
      'Che meraviglia',
    );
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();

    await tester.tap(inFirst('Naviga verso il luogo'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationScreen), findsOneWidget);
    expect(find.textContaining('© OpenStreetMap contributors'), findsOneWidget);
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
    expect(
      find.text('AI non disponibile: suggerimenti automatici'),
      findsOneWidget,
    );
    await tapText(tester, '#granita');
    await tapText(tester, 'Post ME');

    final saved = (await session.demoDatabase.fetchPosts()).single;
    expect(saved.placeId, 'cairoli');
    expect(saved.hashtags, ['granita']);
    expect(saved.imageCredit, contains('Wikimedia'));
    await scrollFeedTo(tester, find.text('Granita sul mare'));
    expect(find.text('Granita sul mare'), findsOneWidget);
  });

  test('se il salvataggio fallisce il mi piace viene annullato', () async {
    final stored = Post(
      id: 'p1',
      authorId: 'altro',
      authorName: 'Altro',
      imageRef: 'card:mare',
      description: 'x',
      createdAt: DateTime(2026),
    );
    // Lettura riuscita, scrittura fallita.
    final offline = JsonBinService(
      client: MockClient(
        (request) async => request.method == 'GET'
            ? http.Response(
                jsonEncode({
                  'posts': [stored.toJson()],
                }),
                200,
              )
            : throw http.ClientException('x'),
      ),
      config: const JsonBinConfig(
        accessKey: 'k',
        binIds: {'users': 'u', 'posts': 'p', 'itineraries': 'i'},
      ),
    );
    await session.signInAsGuest();
    final feed = FeedProvider(seed: SeedDataService(bundle: DiskBundle()))
      ..setSession(session.user, offline);
    await feed.load();
    expect(feed.posts, isNotEmpty);
    await expectLater(
      feed.rate(feed.posts.first, session.user!, 4),
      throwsA(isA<JsonBinException>()),
    );
    expect(feed.posts.first.ratings, isEmpty);
  });

  test('modalità separate e post privati', () async {
    final seed = SeedDataService(bundle: DiskBundle());
    await session.signInAsGuest();
    final guest = session.user!;
    final demoFeed = FeedProvider(seed: seed)
      ..setSession(guest, session.demoDatabase);
    await demoFeed.load();
    expect(demoFeed.posts, isEmpty); // niente post dimostrativi
    await demoFeed.publish(
      Post(
        id: 'p-privato',
        authorId: guest.id,
        authorName: 'Ospite',
        imageRef: 'card:mare',
        description: 'Solo mio',
        createdAt: DateTime(2026, 11, 26),
        isPrivate: true,
      ),
    );
    expect(demoFeed.postById('p-privato'), isNotNull);
    expect(demoFeed.posts.first.id, 'p-privato');

    // Un altro utente non vede il post privato.
    final other = guest.copyWith(displayName: 'Altro');
    final otherFeed = FeedProvider(seed: seed)
      ..setSession(
        UserAccount(
          id: 'altro',
          displayName: other.displayName,
          provider: AuthProvider.demo,
          createdAt: DateTime(2026),
        ),
        session.demoDatabase,
      );
    await otherFeed.load();
    expect(
      otherFeed.posts.map((post) => post.id),
      isNot(contains('p-privato')),
    );

    // La modalità ufficiale non mostra né i post demo né quelli dimostrativi.
    final official = FeedProvider(seed: seed)
      ..setSession(
        UserAccount(
          id: 'g1',
          displayName: 'Google',
          provider: AuthProvider.google,
          createdAt: DateTime(2026),
        ),
        database,
      );
    await official.load();
    expect(official.posts, isEmpty);
  });

  testWidgets('cuore riempito in proporzione alla media', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: FilledHeart(fraction: 0.6)),
      ),
    );
    final clip = tester.widget<ClipRect>(find.byType(ClipRect));
    final rect = clip.clipper!.getClip(const Size(28, 28));
    expect(rect.top, closeTo(28 * 0.4, 0.01));
  });

  testWidgets('radar: senza consenso non parte e lo chiede', (tester) async {
    await signIn();
    await startApp(tester, session);
    await tester.tap(find.byTooltip('Radar Bussola'));
    await tester.pumpAndSettle();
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
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RadarSightView(
            state: RadarState(
              heading: 92,
              pitch: 88,
              readings: [
                for (var i = 0; i < 9; i++) reading('Davanti $i', i * 3.0),
                reading('Dietro', 170),
              ],
            ),
            rangeMeters: 5000,
            onTap: (value) => tapped = value,
          ),
        ),
      ),
    );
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

  test('amici in cima al feed, email solo se pubblica, pulizia demo', () async {
    await session.signInAsGuest();
    final me = session.user!;
    Post post(String id, String author, int day) => Post(
      id: id,
      authorId: author,
      authorName: author,
      imageRef: 'card:mare',
      description: id,
      createdAt: DateTime(2026, 11, day),
    );
    final db = session.demoDatabase;
    await db.addPost(post('vecchio-amico', 'amico', 1));
    await db.addPost(post('nuovo-altro', 'altro', 20));
    await db.addPost(post('seed-1', 'demo-A', 5));
    await session.toggleFollow('amico');
    final feed = FeedProvider(seed: SeedDataService(bundle: DiskBundle()))
      ..setSession(session.user, db);
    await feed.load();
    expect(feed.posts.first.id, 'vecchio-amico');
    expect(feed.postsBy('altro').single.id, 'nuovo-altro');

    expect(await feed.purgeDemo(), 1);
    expect(feed.posts.map((p) => p.id), isNot(contains('seed-1')));

    final withEmail = me.copyWith(email: 'a@b.it');
    expect(withEmail.toRemoteJson()['email'], isNull);
    expect(
      withEmail.copyWith(showEmail: true).toRemoteJson()['email'],
      'a@b.it',
    );
    expect(session.isAdmin, isFalse);
  });
}
