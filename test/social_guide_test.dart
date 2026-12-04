import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/models/audio_guide.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/place.dart';
import 'package:hub_me/models/post.dart';
import 'package:hub_me/models/user_account.dart';
import 'package:hub_me/providers/feed_provider.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:hub_me/services/local_favorites.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:hub_me/services/speech_engine.dart';
import 'package:hub_me/widgets/audio_guide_player.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_support.dart';

/// Motore vocale finto: registra le frasi e le "legge" quando il test vuole.
class FakeSpeech implements SpeechEngine {
  final spoken = <String>[];
  Completer<void>? _current;
  double speed = 1;
  bool failInit = false;

  /// Termina la frase in corso.
  void finish() => _current?.complete();

  @override
  Future<void> init() async {
    if (failInit) throw Exception('nessuna voce');
  }

  @override
  Future<void> speak(String text) {
    spoken.add(text);
    return (_current = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    final current = _current;
    if (current != null && !current.isCompleted) current.complete();
  }

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  /// Lingue con una voce installata.
  Set<String> voices = {'it-IT', 'en-GB', 'fr-FR'};
  String language = 'it-IT';

  @override
  Future<bool> setLanguage(String code) async {
    if (!voices.contains(code)) return false;
    language = code;
    return true;
  }

  @override
  void onProgress(void Function(int offset) callback) {}

  @override
  Future<int?> maxInputLength() async => 4000;

  @override
  Future<void> dispose() async {}
}

Place place(String id, {LocalPick? pick}) => Place(
  id: id,
  name: id,
  municipality: 'Messina',
  overview: 'Panoramica.',
  position: const LatLng(38.19, 15.55),
  localPick: pick,
);

Post post(
  String id,
  String author, {
  String? placeId,
  Map<String, int> ratings = const {},
  UserType? authorType,
  int day = 1,
}) => Post(
  id: id,
  authorId: author,
  authorName: author,
  imageRef: 'card:mare',
  description: id,
  createdAt: DateTime(2026, 11, day),
  placeId: placeId,
  ratings: ratings,
  authorType: authorType,
);

UserAccount account(String id, {Set<String> following = const {}}) =>
    UserAccount(
      id: id,
      displayName: id,
      provider: AuthProvider.google,
      createdAt: DateTime(2026),
      following: following,
      onboardingCompleted: true,
    );

void main() {
  group('audioguida', () {
    test('i testi lunghi si dividono in frasi senza perdere parole', () {
      final long = List.filled(60, 'Parola lunga di prova').join(' ');
      final text = 'Prima frase. Seconda frase! $long. Fine?';
      final chunks = splitForSpeech(text, maxLength: 120);
      expect(chunks.first, 'Prima frase.');
      expect(chunks[1], 'Seconda frase!');
      expect(chunks.every((chunk) => chunk.length <= 120), isTrue);
      expect(chunks.join(' '), text);
    });

    test('i 54 posti hanno una guida in 4 parti, 38 scritte a mano', () async {
      final places = await SeedDataService(bundle: DiskBundle()).loadPlaces();
      expect(places, hasLength(54));
      expect(places.where((p) => p.audioGuide != null), hasLength(38));
      for (final item in places) {
        expect(
          item.guide.sections.map((s) => s.kind),
          GuideSectionKind.values,
          reason: item.id,
        );
      }
      final duomo = places.firstWhere((p) => p.id == 'duomo');
      expect(duomo.guide.sections[2].text, contains('Dina e Clarenza'));
      expect(
        Place.fromJson(duomo.toJson()).audioGuide?.length,
        duomo.audioGuide?.length,
      );
      expect(places.where((p) => p.localPick != null), isNotEmpty);
    });

    test('player: frasi in ordine, pausa, capitoli, velocità e stop', () async {
      final engine = FakeSpeech();
      final guide = const AudioGuide([
        GuideSection(GuideSectionKind.history, 'Uno. Due.'),
        GuideSection(GuideSectionKind.tips, 'Tre.'),
      ]);
      final player = AudioGuideController(guide: guide, engine: engine);
      // Titolo, frasi della sezione, titolo, frase.
      expect(player.chunks.map((c) => c.text), [
        'Storia e contesto.',
        'Uno.',
        'Due.',
        'Consiglio pratico.',
        'Tre.',
      ]);

      await player.play();
      await pumpEventQueue();
      expect(engine.spoken, ['Storia e contesto.']);
      engine.finish();
      await pumpEventQueue();
      expect(engine.spoken.last, 'Uno.');
      expect(player.progress, greaterThan(0));

      await player.pause();
      expect(player.isPlaying, isFalse);
      await player.play();
      await pumpEventQueue();
      expect(engine.spoken.last, 'Uno.', reason: 'riprende dalla stessa frase');

      await player.nextSection();
      await pumpEventQueue();
      expect(player.currentSection, 1);
      expect(engine.spoken.last, 'Consiglio pratico.');

      await player.setSpeed(1.5);
      expect(engine.speed, 1.5);
      await pumpEventQueue();

      engine.finish();
      await pumpEventQueue();
      engine.finish();
      await pumpEventQueue();
      expect(player.finished, isTrue);
      expect(player.progress, 1);

      await player.stop();
      expect(player.index, 0);
      player.dispose();
    });

    test('senza sintesi vocale il player mostra un errore', () async {
      final engine = FakeSpeech()..failInit = true;
      final player = AudioGuideController(
        guide: place('x').guide,
        engine: engine,
      );
      await player.play();
      expect(player.isPlaying, isFalse);
      expect(player.error, contains('non disponibile'));
      player.dispose();
    });
  });

  group('seguiti e amici', () {
    late SessionProvider session;
    late JsonBinService db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      session = SessionProvider(
        auth: AuthService(),
        database: JsonBinService(useEnvironment: false),
      );
      await session.signInAsGuest();
      await session.acceptPrivacy(allowSensors: false);
      await session.saveInterests({Interest.mare});
      db = session.demoDatabase;
    });

    test('i profili salvati con "friends" diventano seguiti', () {
      final old = UserAccount.fromJson({
        'id': 'a',
        'friends': ['b', 'c'],
      });
      expect(old.following, {'b', 'c'});
      expect(old.userType, isNull);
      final json = old.copyWith(userType: UserType.messinese).toJson();
      expect(json['following'], containsAll(['b', 'c']));
      expect(json['friends'], containsAll(['b', 'c']));
      expect(UserAccount.fromJson(json).userType, UserType.messinese);
    });

    test('seguirsi a vicenda rende amici; il feed li mette in cima', () async {
      final me = session.user!.id;
      await db.saveUser(account('amica', following: {me}));
      await db.saveUser(account('seguito'));
      await db.saveUser(account('fan', following: {me}));
      await db.addPost(post('da-altro', 'altro', day: 20));
      await db.addPost(post('da-seguito', 'seguito', day: 10));
      await db.addPost(post('da-amica', 'amica', day: 1));

      await session.toggleFollow('amica');
      await session.toggleFollow('seguito');
      final feed = FeedProvider(seed: SeedDataService(bundle: DiskBundle()))
        ..setSession(session.user, db);
      await feed.load();

      expect(feed.relationTo('amica'), Relation.friend);
      expect(feed.relationTo('seguito'), Relation.following);
      expect(feed.relationTo('fan'), Relation.follower);
      expect(feed.relationTo('altro'), Relation.none);
      expect(feed.posts.map((p) => p.id), [
        'da-amica',
        'da-seguito',
        'da-altro',
      ]);
      expect(feed.friends.map((u) => u.id), ['amica']);
      expect(feed.followerCount(me), 2);

      // Smettere di seguire scioglie l'amicizia.
      await session.toggleFollow('amica');
      feed.setSession(session.user, db);
      expect(feed.relationTo('amica'), Relation.follower);
      expect(session.user!.following, {'seguito'});
    });

    test('scelta messinese salvata nel profilo e copiata nei post', () async {
      await session.setUserType(UserType.messinese);
      final saved = await db.fetchUser(session.user!.id);
      expect(saved!.userType, UserType.messinese);
      final copy = Post.fromJson(
        post('p', 'a', authorType: UserType.messinese).toJson(),
      );
      expect(copy.authorType, UserType.messinese);
    });
  });

  group('preferiti dai messinesi', () {
    test('contano solo i messinesi; i consigli inclusi riempiono la lista', () {
      final places = [
        place('amato'),
        place('turistico'),
        place('consigliato', pick: const LocalPick(score: 8, tip: 'Vai!')),
        place('ignorato'),
      ];
      final posts = [
        post('a', 'luca', placeId: 'amato', ratings: {'sara': 5}),
        post('b', 'anna', placeId: 'amato', authorType: UserType.messinese),
        // Molti voti, ma di turisti: non contano.
        post(
          'c',
          'tom',
          placeId: 'turistico',
          ratings: {'t1': 5, 't2': 5, 't3': 5},
        ),
      ];
      final ranked = rankLocalFavorites(
        places: places,
        posts: posts,
        localUserIds: {'luca', 'sara'},
      );
      expect(ranked.map((f) => f.place.id), ['amato', 'consigliato']);
      expect(ranked.first.recommendations, 2);
      expect(ranked.first.averageRating, 5);
      expect(ranked.first.fromCommunity, isTrue);
      expect(ranked.last.fromCommunity, isFalse);
    });
  });

  group('interfaccia', () {
    late SessionProvider session;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'low_vision': true});
      session = SessionProvider(
        auth: AuthService(),
        database: JsonBinService(useEnvironment: false),
      );
      await session.signInAsGuest();
      await session.acceptPrivacy(allowSensors: false);
      await session.saveInterests({Interest.mare});
    });

    testWidgets(
      'ipovedenti: preferiti, scheda del posto e player con trascrizione',
      (tester) async {
        await startApp(tester, session);
        // Profilo senza scelta: compare il banner.
        expect(find.text('Sei messinese o turista?'), findsOneWidget);
        expect(find.text('I preferiti dai Messinesi'), findsOneWidget);
        await scrollFeedTo(tester, find.text('Scelto dai Messinesi'));
        expect(find.text('Scelto dai Messinesi'), findsWidgets);

        await tester.tap(find.text('Scelto dai Messinesi').first);
        await tester.pumpAndSettle();
        await tapText(tester, 'Ascolta la guida');
        // Player aperto, con comandi e trascrizione dei 4 capitoli.
        expect(find.byType(AudioGuidePlayer), findsOneWidget);
        expect(find.byTooltip('Capitolo successivo'), findsOneWidget);
        expect(find.text('Curiosità e leggende'), findsWidgets);
        await tester.tap(find.text('Nascondi testo'));
        await tester.pumpAndSettle();
        expect(find.text('Mostra testo'), findsOneWidget);
        await tester.tap(find.text('1,5x'));
        await tester.pumpAndSettle();
      },
    );
  });
}
