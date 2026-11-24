import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/main.dart';
import 'package:hub_me/providers/session_provider.dart';
import 'package:hub_me/services/atm_mock_service.dart';
import 'package:hub_me/services/groq_service.dart';
import 'package:hub_me/services/seed_data_service.dart';
import 'package:hub_me/widgets/hub_image.dart';

/// Legge gli asset veri dal disco.
class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

/// Avvia l'app su un telefono piccolo, che fa emergere i testi troppo lunghi.
Future<void> startApp(WidgetTester tester, SessionProvider session) async {
  HubImage.networkEnabled = false;
  tester.view.physicalSize = const Size(360, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bundle = DiskBundle();
  await tester.pumpWidget(HubMeApp(
    session: session,
    seed: SeedDataService(bundle: bundle),
    atm: AtmMockService(bundle: bundle),
    groq: GroqService(apiKey: ''),
  ));
  await session.restore();
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}
