import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/features/feed/post_card.dart';
import 'package:hub_me/features/home/home_screen.dart';
import 'package:hub_me/models/audio_guide.dart';
import 'package:hub_me/models/challenge.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/post.dart';
import 'package:hub_me/models/user_account.dart';
import 'package:hub_me/providers/catalog_provider.dart';
import 'package:hub_me/providers/challenge_provider.dart';
import 'package:hub_me/providers/feed_provider.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:hub_me/services/points_service.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:hub_me/widgets/audio_guide_player.dart';
import 'package:hub_me/widgets/media_carousel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_guide_test.dart' show FakeSpeech;
import 'test_support.dart';

UserAccount user(
  String id, {
  Set<String> following = const {},
  int events = 0,
  Map<String, DateTime> placeCheckIns = const {},
}) => UserAccount(
  id: id,
  displayName: id,
  provider: AuthProvider.google,
  createdAt: DateTime(2026),
  following: following,
  onboardingCompleted: true,
  eventCheckIns: {
    for (var i = 0; i < events; i++) 'evento-$i': DateTime(2026, 1, 1),
  },
  placeCheckIns: placeCheckIns,
);

Post textPost(
  String id,
  String author, {
  bool isDraft = false,
  bool isPrivate = false,
  String imageRef = '',
}) => Post(
  id: id,
  authorId: author,
  authorName: author,
  imageRef: imageRef,
  description: 'Testo $id',
  createdAt: DateTime(2026, 11, 1),
  isDraft: isDraft,
  isPrivate: isPrivate,
);

Future<SessionProvider> guestSession({bool lowVision = false}) async {
  SharedPreferences.setMockInitialValues({'low_vision': lowVision});
  final session = SessionProvider(
    auth: AuthService(),
    database: JsonBinService(useEnvironment: false),
  );
  await session.signInAsGuest();
  await session.acceptPrivacy(allowSensors: false);
  await session.saveInterests({Interest.mare});
  return session;
}

void main() {
  group('punti e sconti', () {
    test('10 per evento, 5 per tappa avventura, massimo 200', () {
      final base = user('a', events: 2);
      expect(PointsService.earned(base), 20);
      final withAdventure = base.copyWith(
        adventureVisits: {'duomo': DateTime(2026), 'faro': DateTime(2026)},
      );
      expect(PointsService.earned(withAdventure), 30);
      expect(PointsService.balance(user('b', events: 25), const []), 200);
    });

    test('sconti: 1 a 50, 2 a 100, 1 a 150, 2 a 200', () {
      expect(PointsService.discountCount(49), 0);
      expect(PointsService.discountCount(50), 1);
      expect(PointsService.discountCount(100), 3);
      expect(PointsService.discountCount(150), 4);
      expect(PointsService.discountCount(200), 6);
      expect(PointsService.next(120)!.points, 150);
      final hundred = PointsService.discounts[1];
      final codes = PointsService.couponCodes('u1', hundred);
      expect(codes, hasLength(2));
      expect(codes.toSet(), hasLength(2), reason: 'due codici diversi');
    });

    test('puntata: massimo 20, o il saldo dell’invitato più povero', () {
      expect(
        PointsService.maxStakeFor(
          creatorAvailable: 80,
          inviteesAvailable: [50, 30],
        ),
        20,
      );
      expect(
        PointsService.maxStakeFor(
          creatorAvailable: 80,
          inviteesAvailable: [50, 12],
        ),
        12,
      );
      expect(
        PointsService.maxStakeFor(creatorAvailable: 7, inviteesAvailable: [50]),
        7,
      );
    });

    test('pareggio: nessuno vince o perde', () {
      final tie = Challenge(
        id: 'c',
        creatorId: 'a',
        goal: ChallengeGoal.places,
        targets: const [ChallengeTarget('duomo', 'Duomo')],
        stake: 10,
        startDate: DateTime(2026),
        endDate: DateTime(2026, 2),
        createdAt: DateTime(2026),
        participants: const [
          ChallengeParticipant(
            id: 'a',
            name: 'a',
            status: ParticipantStatus.accepted,
          ),
          ChallengeParticipant(
            id: 'b',
            name: 'b',
            status: ParticipantStatus.accepted,
          ),
        ],
        scores: const {'a': 1, 'b': 1},
        settledAt: DateTime(2026, 2, 2),
      );
      expect(tie.winners, isEmpty);
      expect(tie.netFor('a'), 0);
      final json = Challenge.fromJson(tie.toJson());
      expect(json.scores, {'a': 1, 'b': 1});
      expect(json.isSettled, isTrue);
    });
  });

  group('sfide tra amici', () {
    test('crea, accetta, conta le tappe e assegna il piatto', () async {
      final session = await guestSession();
      final db = session.demoDatabase;
      final me = session.user!;
      await session.checkInEvent('e1');
      await session.checkInEvent('e2');
      expect(PointsService.earned(session.user!), 20);

      var clock = DateTime.now().subtract(const Duration(minutes: 1));
      final mine = ChallengeProvider(database: db, clock: () => clock)
        ..setUser(session.user, db);
      final ada = user('ada', following: {me.id}, events: 3);
      final bob = user('bob', following: {me.id}, events: 1);
      await mine.load();

      // Bob ha 10 punti: è lui a fissare il limite della puntata.
      await expectLater(
        mine.create(
          goal: ChallengeGoal.places,
          targets: const [
            ChallengeTarget('duomo', 'Duomo'),
            ChallengeTarget('faro', 'Capo Peloro'),
          ],
          friends: [ada, bob],
          stake: 15,
          duration: const Duration(days: 7),
        ),
        throwsA(isA<JsonBinException>()),
      );
      final challenge = await mine.create(
        goal: ChallengeGoal.places,
        targets: const [
          ChallengeTarget('duomo', 'Duomo'),
          ChallengeTarget('faro', 'Capo Peloro'),
        ],
        friends: [ada, bob],
        stake: 10,
        duration: const Duration(days: 7),
      );
      expect(mine.myLocked, 10);
      expect(mine.myAvailable, 10);

      // Gli amici rispondono dai loro telefoni.
      for (final friend in [ada, bob]) {
        final theirs = ChallengeProvider(database: db, clock: () => clock)
          ..setUser(friend, db);
        await theirs.load();
        expect(theirs.invitations.map((c) => c.id), [challenge.id]);
        await theirs.respond(theirs.invitations.single, accept: true);
      }
      await mine.load();
      expect(mine.byId(challenge.id)!.accepted, hasLength(3));
      expect(mine.byId(challenge.id)!.pot, 30);

      // Durante la sfida: io 1 tappa, Ada 2, Bob nessuna.
      await session.recordVisit('duomo');
      final now = DateTime.now();
      final adaAfter = ada.copyWith(placeCheckIns: {'duomo': now, 'faro': now});
      expect(mine.byId(challenge.id)!.canSettleAt(clock), isFalse);

      clock = clock.add(const Duration(days: 8));
      final settled = await mine.settle(mine.byId(challenge.id)!, {
        me.id: session.user!,
        'ada': adaAfter,
        'bob': bob,
      });
      expect(settled.scores, {me.id: 1, 'ada': 2, 'bob': 0});
      expect(settled.winners, {'ada'});
      expect(settled.netFor('ada'), 20);
      expect(settled.netFor(me.id), -10);
      expect(mine.myBalance, 10);
      expect(mine.balanceOf(adaAfter), 50);
      expect(mine.myLocked, 0);

      // Il risultato si decide una volta sola.
      final again = await mine.settle(settled, {
        me.id: session.user!,
        'ada': ada,
        'bob': bob.copyWith(placeCheckIns: {'duomo': now, 'faro': now}),
      });
      expect(again.scores, settled.scores);
    });

    test('senza punti liberi non si può accettare', () async {
      final session = await guestSession();
      final db = session.demoDatabase;
      final me = session.user!;
      await session.checkInEvent('e1');
      final mine = ChallengeProvider(database: db)..setUser(session.user, db);
      final ada = user('ada', following: {me.id}, events: 1);
      final challenge = await mine.create(
        goal: ChallengeGoal.events,
        targets: const [ChallengeTarget('evento', 'Evento')],
        friends: [ada],
        stake: 10,
        duration: const Duration(days: 1),
      );
      // Ada nel frattempo ha puntato i suoi punti altrove.
      final poorAda = ada.copyWith(eventCheckIns: {});
      final theirs = ChallengeProvider(database: db)..setUser(poorAda, db);
      await theirs.load();
      await expectLater(
        theirs.respond(theirs.byId(challenge.id)!, accept: true),
        throwsA(isA<JsonBinException>()),
      );
      await theirs.respond(theirs.byId(challenge.id)!, accept: false);
      expect(
        theirs.byId(challenge.id)!.statusOf('ada'),
        ParticipantStatus.declined,
      );
    });
  });

  group('bozze e solo amici', () {
    test('le bozze le vede solo l’autore; i privati solo gli amici', () async {
      final session = await guestSession();
      final db = session.demoDatabase;
      final me = session.user!.id;
      await db.saveUser(user('amica', following: {me}));
      await db.saveUser(user('fan', following: {me}));
      await db.saveUser(user('seguito'));
      await session.toggleFollow('amica');
      await session.toggleFollow('seguito');
      for (final post in [
        textPost('mia-bozza', me, isDraft: true),
        textPost('bozza-altrui', 'amica', isDraft: true),
        textPost('privato-amica', 'amica', isPrivate: true),
        textPost('privato-fan', 'fan', isPrivate: true),
        textPost('privato-seguito', 'seguito', isPrivate: true),
        textPost('mio-privato', me, isPrivate: true),
        textPost('pubblico', 'fan'),
      ]) {
        await db.addPost(post);
      }
      final feed = FeedProvider(seed: SeedDataService(bundle: DiskBundle()))
        ..setSession(session.user, db);
      await feed.load();
      final ids = feed.posts.map((p) => p.id).toSet();
      expect(ids, containsAll(['privato-amica', 'mio-privato', 'pubblico']));
      expect(
        ids.intersection({
          'mia-bozza',
          'bozza-altrui',
          'privato-fan',
          'privato-seguito',
        }),
        isEmpty,
      );
      expect(feed.myDrafts.map((p) => p.id), ['mia-bozza']);

      // Pubblicare la bozza la porta nel feed.
      await feed.publish(feed.myDrafts.single.copyWith(isDraft: false));
      expect(feed.myDrafts, isEmpty);
      expect(feed.posts.map((p) => p.id), contains('mia-bozza'));
    });
  });

  group('audioguida in più lingue', () {
    test('cambia voce e capitoli; avvisa se manca la voce', () async {
      final engine = FakeSpeech();
      final player = AudioGuideController(
        guide: const AudioGuide([
          GuideSection(GuideSectionKind.history, 'Uno.'),
        ]),
        engine: engine,
      );
      await player.play();
      await pumpEventQueue();
      expect(engine.spoken.last, 'Storia e contesto.');

      final english = const AudioGuide([
        GuideSection(GuideSectionKind.history, 'One.'),
      ]);
      expect(await player.setLanguage(GuideLanguage.en, english), isNull);
      await pumpEventQueue();
      expect(engine.language, 'en-GB');
      expect(player.chunks.map((c) => c.text), [
        'History and context.',
        'One.',
      ]);
      expect(engine.spoken.last, 'History and context.');

      // Nessuna voce spagnola sul telefono finto.
      final error = await player.setLanguage(
        GuideLanguage.es,
        const AudioGuide([GuideSection(GuideSectionKind.history, 'Uno.')]),
      );
      expect(error, contains('Español'));
      expect(player.language, GuideLanguage.en);
      expect(engine.language, 'en-GB');
      player.dispose();
    });
  });

  group('interfaccia', () {
    testWidgets('post senza foto: layout compatto con badge solo amici', (
      tester,
    ) async {
      final session = await guestSession();
      await startApp(tester, session);
      final context = tester.element(find.byType(HomeScreen));
      await context.read<FeedProvider>().publish(
        textPost(
          'solo-testo',
          session.user!.id,
          isPrivate: true,
        ).copyWith(createdAt: DateTime.now()),
      );
      await tester.pumpAndSettle();
      await scrollFeedTo(tester, find.text('Testo solo-testo'));
      final card = find.ancestor(
        of: find.text('Testo solo-testo'),
        matching: find.byType(PostCard),
      );
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(MediaCarousel)),
        findsNothing,
      );
      expect(
        find.descendant(of: card, matching: find.text('Solo amici')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byTooltip('Commenti')),
        findsWidgets,
      );
    });

    testWidgets('il filtro "Nascosti" passa in prima posizione', (
      tester,
    ) async {
      final session = await guestSession();
      await startApp(tester, session);
      await tapText(tester, 'Posti');
      final context = tester.element(find.byType(HomeScreen));
      final catalog = context.read<CatalogProvider>();
      expect(find.byKey(const ValueKey('hidden-filter')), findsNothing);
      await catalog.toggleHidden(catalog.places.first.id);
      await tester.pumpAndSettle();
      final first = tester.widget<FilterChip>(find.byType(FilterChip).first);
      expect(first.key, const ValueKey('hidden-filter'));
      expect(find.text('Nascosti (1)'), findsOneWidget);
    });
  });
}
