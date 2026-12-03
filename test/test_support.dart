import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show RefreshIndicator;
import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/main.dart';
import 'package:hub_me/models/itinerary.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/atm_mock_service.dart';
import 'package:hub_me/services/groq_service.dart';
import 'package:hub_me/services/notification_service.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:hub_me/widgets/hub_image.dart';

/// Legge gli asset veri dal disco.
class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());

  // Lettura diretta: per i file grandi il bundle userebbe un isolate, che
  // l'orologio simulato dei test non aspetta.
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();
}

/// Registra i promemoria invece di usare Android.
class FakeNotifications extends NotificationService {
  final Map<int, Itinerary> scheduled = {};

  @override
  Future<ReminderResult> schedule(
    Itinerary itinerary, {
    bool askPermission = true,
  }) async {
    if (!itinerary.canScheduleReminder(DateTime.now())) {
      return ReminderResult.tooLate;
    }
    scheduled[itinerary.notificationId] = itinerary;
    return ReminderResult.scheduled;
  }

  @override
  Future<void> cancel(Itinerary itinerary) async =>
      scheduled.remove(itinerary.notificationId);

  @override
  Future<void> cancelAll() async => scheduled.clear();
}

/// Avvia l'app su un telefono piccolo, che fa emergere i testi troppo lunghi.
Future<void> startApp(
  WidgetTester tester,
  SessionProvider session, {
  FakeNotifications? notifications,
}) async {
  HubImage.networkEnabled = false;
  tester.view.physicalSize = const Size(360, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bundle = DiskBundle();
  await tester.pumpWidget(
    HubMeApp(
      session: session,
      seed: SeedDataService(bundle: bundle),
      atm: AtmMockService(bundle: bundle),
      groq: GroqService(apiKey: ''),
      notifications: notifications ?? FakeNotifications(),
    ),
  );
  await session.restore();
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  // Elemento non ancora costruito in fondo a una lista: si scorre giù.
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .last,
    );
  }
  // Si scorre solo se serve: altrimenti si sposterebbero anche le sezioni
  // laterali della schermata principale.
  final rect = tester.getRect(find.text(text));
  // Si esclude la fascia in basso coperta dalla barra di navigazione.
  final size = tester.view.physicalSize;
  final screen = Rect.fromLTWH(0, 0, size.width, size.height - 120);
  if (!screen.contains(rect.center)) {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Nella Home i post stanno sotto "I preferiti dai Messinesi": si scorre il
/// feed finché [finder] non è visibile.
Future<void> scrollFeedTo(WidgetTester tester, Finder finder) async {
  final feed = find
      .descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 30 && finder.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(feed, const Offset(0, -250));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}
