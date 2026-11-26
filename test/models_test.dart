import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/models/atm.dart';
import 'package:hub_me/models/event.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/itinerary.dart';
import 'package:hub_me/models/place.dart';
import 'package:hub_me/models/post.dart';
import 'package:hub_me/models/radar.dart';
import 'package:hub_me/models/user_account.dart';
import 'package:latlong2/latlong.dart';

/// Passa davvero dal testo JSON, come farà JSONBin.
Map<String, dynamic> viaJson(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void main() {
  final date = DateTime.utc(2026, 12, 8, 9, 30).toLocal();
  const point = LatLng(38.1858, 15.5561);

  test('ogni modello sopravvive a salvataggio e rilettura', () {
    final user = UserAccount(
      id: 'u1',
      displayName: 'Demo',
      provider: AuthProvider.google,
      createdAt: date,
      interests: {Interest.mare, Interest.luoghiDiCulto},
      onboardingCompleted: true,
    ).toJson();
    expect(UserAccount.fromJson(viaJson(user)).toJson(), user);

    final post = Post(
      id: 'p1',
      authorId: 'u1',
      authorName: 'Demo',
      imageRef: 'https://example.com/a.jpg',
      description: 'Ciao',
      createdAt: date,
      position: point,
      hashtags: ['messina'],
      ratings: {'u2': 4},
      comments: [
        Comment(
          id: 'c1',
          authorId: 'u2',
          authorName: 'Ospite',
          text: 'Bello',
          createdAt: date,
        ),
      ],
    ).toJson();
    expect(Post.fromJson(viaJson(post)).toJson(), post);

    final event = Event(
      id: 'e1',
      title: 'Evento',
      description: '',
      municipality: 'Taormina',
      venue: 'Teatro',
      position: point,
      startDate: date,
      endDate: date,
      reviews: [
        EventReview(
          id: 'r1',
          authorId: 'u1',
          authorName: 'Demo',
          rating: 4,
          text: 'Ok',
          createdAt: date,
          isVerifiedParticipant: true,
        ),
      ],
    ).toJson();
    expect(Event.fromJson(viaJson(event)).toJson(), event);

    final itinerary = Itinerary(
      id: 'i1',
      ownerId: 'u1',
      title: 'Weekend',
      startDate: date,
      endDate: date,
      notificationId: 7,
      stops: const [
        ItineraryStop(type: StopType.event, refId: 'e1', title: 'Evento'),
      ],
    ).toJson();
    expect(Itinerary.fromJson(viaJson(itinerary)).toJson(), itinerary);

    final line = const AtmLine(
      id: 'l1',
      name: 'Tram',
      type: AtmLineType.tram,
      stopIds: ['s1'],
      path: [point],
      headwayMinutes: 15,
    ).toJson();
    expect(AtmLine.fromJson(viaJson(line)).toJson(), line);
  });

  test('un JSON vuoto o con tipi sbagliati non genera errori', () {
    final bad = <String, dynamic>{
      'id': 5,
      'position': {'lat': 999, 'lng': 'x'},
      'comments': ['x', 3],
      'interests': ['inesistente'],
    };
    for (final json in [<String, dynamic>{}, bad]) {
      expect(Post.fromJson(json).canNavigate, isFalse);
      expect(Post.fromJson(json).comments, isEmpty);
      expect(UserAccount.fromJson(json).interests, isEmpty);
      expect(Event.fromJson(json).averageRating, isNull);
      expect(Place.fromJson(json).municipality, 'Messina');
      expect(Itinerary.fromJson(json).stops, isEmpty);
      expect(AtmLine.fromJson(json).path, isEmpty);
    }
  });

  test('"Cairoli" trova Piazza Cairoli, Messina', () {
    const place = Place(
      id: 'cairoli',
      name: 'Piazza Cairoli',
      municipality: 'Messina',
      overview: '',
      position: point,
    );
    expect(place.matches(' cairoli '), isTrue);
    expect(place.matches('duomo'), isFalse);
    expect(place.matches(''), isFalse);
    expect(place.fullName, 'Piazza Cairoli, Messina');
  });

  test('il promemoria cade 2 giorni prima alle 10, anche a fine mese', () {
    Itinerary starting(DateTime start) => Itinerary(
          id: 'i',
          ownerId: 'u',
          title: '',
          startDate: start,
          endDate: start,
          notificationId: 1,
        );
    expect(starting(DateTime(2027, 1, 1)).reminderAt,
        DateTime(2026, 12, 30, 10));
    // Attraverso il cambio dell'ora (28/03/2027) resta alle 10.
    expect(starting(DateTime(2027, 3, 29)).reminderAt,
        DateTime(2027, 3, 27, 10));
  });

  test('la differenza tra angoli attraversa correttamente il Nord', () {
    expect(RadarReading.angleDifference(1, 359), 2);
    expect(RadarReading.angleDifference(359, 1), -2);
    expect(RadarReading.angleDifference(90, 90), 0);
  });
}
