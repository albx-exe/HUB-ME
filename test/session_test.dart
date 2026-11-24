import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hub_me/main.dart';
import 'package:hub_me/models/interest.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/auth_service.dart';
import 'package:hub_me/services/jsonbin_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late JsonBinService database;
  SessionProvider newSession() =>
      SessionProvider(auth: AuthService(), database: database);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = JsonBinService(useEnvironment: false);
  });

  Future<SessionProvider> start(WidgetTester tester) async {
    // Telefono piccolo: fa emergere i testi che escono dallo schermo.
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = newSession();
    await tester.pumpWidget(HubMeApp(session: session));
    await session.restore();
    await tester.pumpAndSettle();
    return session;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('percorso completo: demo, privacy, interessi, home',
      (tester) async {
    final session = await start(tester);
    expect(find.text('Google non configurato'), findsOneWidget);
    await tapText(tester, 'Entra in modalità Demo');

    // Il consenso non è preselezionato e "Continua" resta disattivato.
    expect(find.text('La tua privacy'), findsOneWidget);
    await tapText(tester, 'Continua');
    expect(session.step, SessionStep.privacy);
    await tapText(tester, 'Ho letto l’informativa e accetto');
    await tapText(tester, 'Continua');

    expect(session.sensorsAllowed, isFalse);
    expect(find.text('Cosa ti piace?'), findsOneWidget);
    await tapText(tester, 'Inizia a esplorare');
    expect(session.step, SessionStep.onboarding);
    await tapText(tester, 'Mare');
    await tapText(tester, 'Inizia a esplorare');

    expect(session.step, SessionStep.ready);
    final saved = await database.fetchUser(session.user!.id);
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
    expect(find.text('Entra in modalità Demo'), findsOneWidget);
    expect(await database.fetchUser(saved.id), isNull);
  });

  testWidgets('rifiutando la privacy si torna al login senza salvare',
      (tester) async {
    final session = await start(tester);
    await tapText(tester, 'Entra in modalità Demo');
    final id = session.user!.id;
    await tapText(tester, 'Rifiuta ed esci');
    expect(session.step, SessionStep.login);
    expect(await database.fetchUser(id), isNull);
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

  test('prima del consenso nessuna richiesta parte verso il database',
      () async {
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

    // Senza rete l'onboarding si completa lo stesso, da inviare più tardi.
    await session.acceptPrivacy(allowSensors: false);
    expect(await session.saveInterests({Interest.mare}), isFalse);
    expect(session.step, SessionStep.ready);
    final before = calls;
    await newSession().restore();
    expect(calls, greaterThan(before));
  });
}
