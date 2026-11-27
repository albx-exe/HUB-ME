import 'package:hub_me/services/place_search_service.dart';
import 'package:hub_me/services/rewards_service.dart';
import 'package:hub_me/core/constants/territory.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hub_me/core/utils/geo_utils.dart';
import 'package:hub_me/models/post.dart';
import 'package:hub_me/models/radar.dart';
import 'package:hub_me/services/atm_mock_service.dart';
import 'package:hub_me/services/groq_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:hub_me/services/radar_math.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:hub_me/services/sensor_radar_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_support.dart';

Post post(String id, {String text = 'Bello'}) => Post(
  id: id,
  authorId: 'autore',
  authorName: 'Nome Segreto',
  imageRef: '',
  description: text,
  createdAt: DateTime(2026, 11, 24),
);

Comment comment(String id) => Comment(
  id: id,
  authorId: 'u2',
  authorName: 'Nome Segreto',
  text: 'Commento $id',
  createdAt: DateTime(2026, 11, 24),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('JSONBin', () {
    const config = JsonBinConfig(
      accessKey: 'chiave',
      binIds: {'users': 'bu', 'posts': 'bp', 'itineraries': 'bi'},
    );

    test('demo locale: post, commento e mi piace', () async {
      final service = JsonBinService(useEnvironment: false);
      await service.addPost(post('1'));
      await service.addComment('1', comment('c'));
      await service.setRating('1', 'u', 4);
      await service.setRating('1', 'v', 9); // ricondotto a 5
      var saved = (await service.fetchPosts()).single;
      expect(saved.comments.single.id, 'c');
      expect(saved.ratings, {'u': 4, 'v': 5});
      expect(saved.averageRating, 4.5);
      await service.setRating('1', 'u', null);
      saved = (await service.fetchPosts()).single;
      expect(saved.ratings, {'v': 5});
      // Solo l'autore può eliminare il proprio post.
      await service.deletePost('1', 'qualcun-altro');
      expect(await service.fetchPosts(), hasLength(1));
      await service.deleteUserData('u2');
      expect((await service.fetchPosts()).single.comments, isEmpty);
    });

    test('in rete: scritture contemporanee dello stesso telefono', () async {
      var stored = '{"posts": []}';
      final client = MockClient((request) async {
        expect(request.headers['X-Access-Key'], 'chiave');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        if (request.method == 'PUT') stored = request.body;
        return http.Response.bytes(utf8.encode(stored), 200);
      });
      final service = JsonBinService(client: client, config: config);
      await service.addPost(post('1', text: 'Perché è così'));
      await Future.wait([
        for (var i = 0; i < 5; i++) service.addComment('1', comment('$i')),
      ]);
      final saved = (await service.fetchPosts()).single;
      expect(saved.comments.length, 5);
      expect(saved.description, 'Perché è così');
    });

    test('senza rete: legge la copia locale ma segnala le scritture', () async {
      var online = true;
      final client = MockClient((request) async {
        if (!online) throw http.ClientException('offline');
        return http.Response(
          jsonEncode({
            'posts': [post('1').toJson()],
          }),
          200,
        );
      });
      final service = JsonBinService(client: client, config: config);
      await service.fetchPosts();
      online = false;
      expect((await service.fetchPosts()).length, 1);
      expect(service.isShowingCachedData, isTrue);
      expect(service.addPost(post('2')), throwsA(isA<JsonBinException>()));
    });

    test('un bin con formato inatteso non viene mai sovrascritto', () async {
      var puts = 0;
      final client = MockClient((request) async {
        if (request.method == 'PUT') puts++;
        return http.Response('{"altro": 1}', 200);
      });
      final service = JsonBinService(client: client, config: config);
      await expectLater(
        service.addPost(post('1')),
        throwsA(isA<JsonBinException>()),
      );
      expect(puts, 0);
    });
  });

  group('Groq', () {
    http.Response reply(Object content) => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'choices': [
            {
              'message': {'content': jsonEncode(content)},
            },
          ],
        }),
      ),
      200,
    );

    test('pulisce gli hashtag', () async {
      final service = GroqService(
        apiKey: 'k',
        client: MockClient(
          (_) async => reply({
            'hashtags': ['#Città Metropolitana', '#mare', 'mare', '!!'],
          }),
        ),
      );
      final result = await service.suggestHashtags(description: 'x');
      expect(result.isAi, isTrue);
      expect(result.value, ['cittàmetropolitana', 'mare']);
    });

    test('errori e assenza di chiave usano l’alternativa locale', () async {
      for (final service in [
        GroqService(apiKey: ''),
        GroqService(
          apiKey: 'k',
          client: MockClient((_) async => http.Response('', 429)),
        ),
        GroqService(
          apiKey: 'k',
          client: MockClient((_) async => http.Response('non json', 200)),
        ),
      ]) {
        final result = await service.suggestHashtags(
          description: 'Granita al mare',
          placeName: 'Piazza Cairoli, Messina',
        );
        expect(result.isAi, isFalse);
        expect(
          result.value,
          containsAll(['messina', 'piazzacairoli', 'granita', 'mare']),
        );
      }
    });

    test('sintesi: niente nomi inviati e risposta riutilizzata', () async {
      var calls = 0;
      final service = GroqService(
        apiKey: 'k',
        client: MockClient((request) async {
          calls++;
          expect(request.body, isNot(contains('Nome Segreto')));
          return reply({'sintesi': 'Piace.'});
        }),
      );
      for (var i = 0; i < 2; i++) {
        final result = await service.summarizeOpinions(
          placeName: 'Duomo',
          posts: [post('1')],
        );
        expect(result.value, 'Piace.');
      }
      expect(calls, 1);
      final empty = await service.summarizeOpinions(
        placeName: 'Duomo',
        posts: [],
      );
      expect(empty.isAi, isFalse);
      expect(calls, 1);
    });
  });

  group('Dati iniziali, premi e ricerca', () {
    test('posti di tutta la provincia, validi e senza doppioni', () async {
      final places = await SeedDataService(bundle: DiskBundle()).loadPlaces();
      expect(places.length, greaterThanOrEqualTo(50));
      expect(places.map((p) => p.id).toSet().length, places.length);
      for (final place in places) {
        expect(place.position.latitude, inInclusiveRange(37.7, 38.9));
        expect(place.position.longitude, inInclusiveRange(14.2, 15.7));
        expect(placeCategories.keys, contains(place.category));
      }
      expect(places.map((p) => p.municipality).toSet().length, greaterThan(20));
      expect(
        places.where((p) => p.matches('Cairoli')).first.fullName,
        'Piazza Cairoli, Messina',
      );
    });

    test('premi: soglie, vicinanza e codice stabile', () {
      expect(RewardsService.unlocked(2), isEmpty);
      expect(RewardsService.unlocked(6).map((r) => r.visits), [3, 6]);
      expect(RewardsService.next(6)!.visits, 10);
      final reward = RewardsService.rewards.first;
      expect(
        RewardsService.couponCode('u1', reward),
        RewardsService.couponCode('u1', reward),
      );
      expect(
        RewardsService.couponCode('u1', reward),
        isNot(RewardsService.couponCode('u2', reward)),
      );
      const duomo = LatLng(38.192231, 15.555286);
      expect(
        RewardsService.isNear(duomo, const LatLng(38.1925, 15.5555)),
        isTrue,
      );
      expect(RewardsService.isNear(duomo, const LatLng(38.2, 15.56)), isFalse);
    });

    test('ricerca posti: risultati OpenStreetMap con categoria', () async {
      final search = PlaceSearchService(
        client: MockClient((request) async {
          expect(request.headers['User-Agent'], contains('HubME'));
          expect(request.url.queryParameters['bounded'], '1');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'lat': '38.1858',
                  'lon': '15.5561',
                  'name': 'Pasticceria di prova',
                  'category': 'amenity',
                  'type': 'cafe',
                  'address': {'road': 'Piazza Cairoli', 'city': 'Messina'},
                },
                {'lat': 'x', 'lon': '1'},
              ]),
            ),
            200,
          );
        }),
      );
      final results = await search.search('pasticceria');
      expect(results, hasLength(1));
      expect(results.single.category, 'ristorante');
      expect(results.single.municipality, 'Messina');
      expect(await search.search('ab'), isEmpty);
    });
  });
  group('ATM simulato', () {
    final now = DateTime(2026, 12, 8, 10, 3, 20);
    final atm = AtmMockService(bundle: DiskBundle(), clock: () => now);
    const cairoli = LatLng(38.185837, 15.556077);
    const museo = LatLng(38.217, 15.564303);

    test('fermate e linee reali', () async {
      final lines = await atm.getLines();
      expect(lines.map((l) => l.id), containsAll(['28', '1', '32']));
      expect(lines.every((l) => l.notice.isNotEmpty), isTrue);
      final nearest = await atm.findNearestStop(cairoli);
      expect(nearest!.$2, lessThan(150));
    });

    test('propone viaggi plausibili tra Cairoli e il Museo', () async {
      final trips = await atm.planTrips(from: cairoli, to: museo);
      expect(trips, isNotEmpty);
      for (final trip in trips) {
        expect(trip.estimatedArrival.isBefore(now), isFalse);
        expect(
          trip.estimatedArrival.difference(now).inMinutes,
          lessThanOrEqualTo(trip.line.headwayMinutes + 25),
        );
        expect(trip.rideDuration.inMinutes, inInclusiveRange(3, 40));
        expect(trip.boardingStop.id, isNot(trip.alightingStop.id));
      }
    });

    test('verso Gravitelli propone anche la linea 16', () async {
      final lines = await atm.getLines();
      expect(lines.length, greaterThanOrEqualTo(20));
      final trips = await atm.planTrips(
        from: cairoli,
        to: const LatLng(38.1945515, 15.5404961),
      );
      expect(trips.map((trip) => trip.line.id), contains('16'));
    });

    test('Taormina non è raggiungibile con ATM', () async {
      expect(
        await atm.planTrips(
          from: cairoli,
          to: const LatLng(37.852371, 15.292271),
        ),
        isEmpty,
      );
    });

    test('il mezzo è davvero alla fermata all’orario annunciato', () async {
      for (final (from, to) in [(cairoli, museo), (museo, cairoli)]) {
        for (final trip in await atm.planTrips(from: from, to: to)) {
          final later = AtmMockService(
            bundle: DiskBundle(),
            clock: () => trip.estimatedArrival,
          );
          final vehicles = await later.watchVehicles(trip.line.id).first;
          final closest = vehicles
              .map(
                (v) => distanceMeters(v.position, trip.boardingStop.position),
              )
              .reduce(math.min);
          expect(closest, lessThan(60), reason: trip.line.name);
        }
      }
    });

    test('i mezzi avanzano alla velocità prevista', () async {
      final line = (await atm.getLines()).firstWhere((l) => l.id == '28');
      final before = await atm.watchVehicles('28').first;
      final after = await AtmMockService(
        bundle: DiskBundle(),
        clock: () => now.add(const Duration(seconds: 10)),
      ).watchVehicles('28').first;
      var compared = 0;
      for (final vehicle in before) {
        final next = after.where((v) => v.id == vehicle.id).firstOrNull;
        if (next == null) continue;
        compared++;
        expect(
          distanceMeters(vehicle.position, next.position),
          lessThanOrEqualTo(line.averageSpeedKmh / 3.6 * 10 + 1),
        );
      }
      expect(compared, greaterThan(0));
      expect(await atm.watchVehicles('inesistente').first, isEmpty);
    });
  });

  group('Radar', () {
    test('direzioni cardinali e distanza', () {
      const a = LatLng(38.19, 15.55);
      expect(bearingDegrees(a, const LatLng(38.20, 15.55)), closeTo(0, 0.1));
      expect(bearingDegrees(a, const LatLng(38.19, 15.56)), closeTo(90, 0.1));
      expect(bearingDegrees(a, const LatLng(38.18, 15.55)), closeTo(180, 0.1));
      expect(bearingDegrees(a, const LatLng(38.19, 15.54)), closeTo(270, 0.1));
      expect(distanceMeters(a, const LatLng(38.20, 15.55)), closeTo(1112, 3));
    });

    test('bersagli filtrati, ordinati e orientati', () {
      RadarTarget target(String id, double lat, double lng) => RadarTarget(
        id: id,
        type: RadarTargetType.place,
        title: id,
        position: LatLng(lat, lng),
      );
      final readings = computeReadings(
        targets: [
          target('lontano', 39, 15.55),
          target('est', 38.19, 15.57),
          target('nord', 38.20, 15.55),
        ],
        position: const LatLng(38.19, 15.55),
        heading: 90,
        maxMeters: 5000,
      );
      expect(readings.map((r) => r.target.id), ['nord', 'est']);
      expect(readings[0].relativeAngle, closeTo(-90, 0.1)); // a sinistra
      expect(readings[1].relativeAngle, closeTo(0, 0.1)); // davanti
    });

    test('inclinazione: orientamenti e verso del giroscopio', () {
      final upright = TiltFilter()..addAccelerometer(9.8, 0);
      expect(upright.pitch, closeTo(90, 0.1));
      final flat = TiltFilter()..addAccelerometer(0, 9.8);
      expect(flat.pitch, closeTo(0, 0.1));
      // Alzando il bordo superiore la rotazione attorno a X è positiva.
      flat.addGyroscope(1, 0.02);
      expect(flat.pitch, greaterThan(1));
    });

    test('l’accelerometro annulla la deriva del giroscopio', () {
      final filter = TiltFilter()..addAccelerometer(9.8, 0);
      for (var i = 0; i < 3000; i++) {
        filter.addAccelerometer(9.8, 0);
        filter.addGyroscope(0.02, 0.02); // errore costante per 60 secondi
      }
      // Senza correzione l'errore sarebbe di quasi 69 gradi.
      expect(filter.pitch, closeTo(90, 1));
    });

    test('la bussola smussata attraversa il Nord senza salti', () {
      final filter = HeadingFilter()..add(359);
      for (var i = 0; i < 40; i++) {
        filter.add(3);
        final distance = RadarReading.angleDifference(filter.heading!, 1).abs();
        expect(distance, lessThanOrEqualTo(2.01));
      }
      expect(filter.heading, closeTo(3, 0.1));
    });

    test('cambio vista con isteresi e dissolvenza', () {
      final selector = RadarViewSelector();
      expect(selector.update(90), RadarView.radar);
      expect(selector.update(58), RadarView.radar);
      expect(selector.update(45), RadarView.map);
      expect(selector.update(58), RadarView.map);
      expect(selector.update(70), RadarView.radar);
      expect(RadarViewSelector.mapBlend(90), 0);
      expect(RadarViewSelector.mapBlend(57.5), closeTo(0.5, 0.01));
      expect(RadarViewSelector.mapBlend(10), 1);
    });

    test('senza consenso privacy i sensori non partono', () async {
      final service = SensorRadarService();
      expect(
        await service.start(privacyConsent: false),
        RadarStartResult.privacyConsentMissing,
      );
      expect(service.isRunning, isFalse);
      service.dispose();
    });
  });
}
