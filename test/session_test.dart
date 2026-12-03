import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/models/user_account.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_support.dart';

void main() {
  late JsonBinService database;
  SessionProvider newSession() =>
      SessionProvider(auth: AuthService(), database: database);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = JsonBinService(useEnvironment: false);
  });

  Future<SessionProvider> start(WidgetTester tester) async {
    final session = newSession();
    await startApp(tester, session);
    return session;
  }

  testWidgets('percorso completo: demo, privacy, interessi, home', (
    tester,
  ) async {
    final session = await start(tester);
    expect(find.text('Google non configurato'), findsOneWidget);
    expect(find.textContaining('Demo'), findsNothing);
    await session.signInAsGuest();
    await tester.pumpAndSettle();

    // Il consenso non è preselezionato e "Continua" resta disattivato.
    expect(find.text('La tua privacy'), findsOneWidget);
    await tapText(tester, 'Continua');
    expect(session.step, SessionStep.privacy);
    await tapText(tester, 'Ho letto l’informativa e accetto');
    await tapText(tester, 'Continua');

    expect(session.sensorsAllowed, isFalse);
    // Prima la scelta tra messinese e turista, salvata nel profilo.
    expect(find.text('Chi sei?'), findsOneWidget);
    await tapText(tester, 'Continua');
    expect(find.text('Chi sei?'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Messinese')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Continua');
    expect(session.user!.userType, UserType.messinese);
    expect(find.text('Cosa ti piace?'), findsOneWidget);
    await tapText(tester, 'Inizia a esplorare');
    expect(session.step, SessionStep.onboarding);
    await tester.scrollUntilVisible(
      find.text('Mare'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(tester, 'Mare');
    await tapText(tester, 'Inizia a esplorare');

    expect(session.step, SessionStep.ready);
    // La Demo salva solo nel suo archivio, mai nei dati ufficiali.
    final saved = await session.demoDatabase.fetchUser(session.user!.id);
    expect(await database.fetchUser(session.user!.id), isNull);
    expect(saved!.interests, {Interest.mare});

    // Profilo: consenso ai sensori concesso in seguito.
    await tester.tap(find.byTooltip('Profilo'));
    await tester.pumpAndSettle();
    await tapText(tester, 'GPS, bussola e giroscopio');
    expect(session.sensorsAllowed, isTrue);

    // Cancellazione dei dati.
    await tapText(tester, 'Cancella i miei dati');
    await tapText(tester, 'Cancella');
    expect(session.step, SessionStep.login);
    expect(find.text('Google non configurato'), findsOneWidget);
    expect(await session.demoDatabase.fetchUser(saved.id), isNull);
  });

  testWidgets('rifiutando la privacy si torna al login senza salvare', (
    tester,
  ) async {
    final session = await start(tester);
    await session.signInAsGuest();
    await tester.pumpAndSettle();
    final id = session.user!.id;
    await tapText(tester, 'Rifiuta ed esci');
    expect(session.step, SessionStep.login);
    expect(await session.demoDatabase.fetchUser(id), isNull);
  });

  test('alla riapertura la sessione viene ripristinata', () async {
    final first = newSession();
    await first.restore();
    await first.signInAsGuest();
    await first.acceptPrivacy(allowSensors: true);
    await first.saveInterests({Interest.cultura});

    final second = newSession();
    await second.restore();
    expect(second.step, SessionStep.ready);
    expect(second.sensorsAllowed, isTrue);
    expect(second.user!.id, first.user!.id);

    // Uscendo e rientrando, lo stesso ospite non ripete nulla.
    await second.signOut();
    expect(second.step, SessionStep.login);
    expect(second.sensorsAllowed, isFalse);
    await second.signInAsGuest();
    expect(second.step, SessionStep.ready);
  });

  test('la modalità Demo non contatta mai il database ufficiale', () async {
    var calls = 0;
    database = JsonBinService(
      client: MockClient((_) async {
        calls++;
        throw http.ClientException('offline');
      }),
      config: const JsonBinConfig(
        accessKey: 'k',
        binIds: {'users': 'u', 'posts': 'p', 'itineraries': 'i'},
      ),
    );
    final session = newSession();
    await session.restore();
    await session.signInAsGuest();
    expect(calls, 0);

    // La Demo lavora solo sul telefono: nemmeno dopo il consenso si
    // contatta il database ufficiale.
    await session.acceptPrivacy(allowSensors: false);
    expect(await session.saveInterests({Interest.mare}), isTrue);
    expect(session.step, SessionStep.ready);
    await newSession().restore();
    expect(calls, 0);
  });
}
