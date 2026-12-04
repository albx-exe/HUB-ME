import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/privacy/privacy_screen.dart';
import 'providers/adventure_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/challenge_provider.dart';
import 'providers/feed_provider.dart';
import 'providers/session_provider.dart';
import 'providers/theme_provider.dart';
import 'services/atm_mock_service.dart';
import 'services/atm_service.dart';
import 'services/auth_service.dart';
import 'services/groq_service.dart';
import 'services/jsonbin_service.dart';
import 'services/media_service.dart';
import 'services/notification_service.dart';
import 'services/seed_data_service.dart';
import 'widgets/hub_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final session = SessionProvider(
    auth: AuthService(),
    database: JsonBinService(),
  );
  runApp(
    HubMeApp(
      session: session,
      seed: SeedDataService(),
      // Per usare le vere API ATM basta cambiare questa riga.
      atm: AtmMockService(),
      groq: GroqService(),
      notifications: NotificationService(),
    ),
  );
  session.restore();
}

class HubMeApp extends StatelessWidget {
  HubMeApp({
    super.key,
    required this.session,
    required this.seed,
    required this.atm,
    required this.groq,
    required this.notifications,
    MediaService? media,
  }) : media = media ?? MediaService();

  final SessionProvider session;
  final SeedDataService seed;
  final AtmService atm;
  final GroqService groq;
  final NotificationService notifications;
  final MediaService media;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProxyProvider<SessionProvider, FeedProvider>(
          create: (_) => FeedProvider(seed: seed),
          update: (_, session, feed) =>
              feed!..setSession(session.user, session.store),
        ),
        ChangeNotifierProxyProvider<SessionProvider, CatalogProvider>(
          create: (_) => CatalogProvider(seed),
          update: (_, session, catalog) => catalog!..setDatabase(session.store),
        ),
        // Segue la sessione: uscendo, itinerari e promemoria spariscono.
        ChangeNotifierProxyProvider<SessionProvider, AdventureProvider>(
          lazy: false,
          create: (_) => AdventureProvider(
            database: session.store,
            notifications: notifications,
          ),
          update: (_, session, adventure) =>
              adventure!..setUser(session.user, session.store),
        ),
        // Sfide e punti: seguono la sessione come gli itinerari.
        ChangeNotifierProxyProvider<SessionProvider, ChallengeProvider>(
          create: (_) => ChallengeProvider(database: session.store),
          update: (_, session, challenges) =>
              challenges!..setUser(session.user, session.store),
        ),
        Provider.value(value: seed),
        Provider.value(value: media),
        Provider.value(value: atm),
        Provider.value(value: groq),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: context.watch<ThemeProvider>().lowVision
              ? AppTheme.highContrast
              : AppTheme.light,
          darkTheme: context.watch<ThemeProvider>().lowVision
              ? AppTheme.highContrast
              : AppTheme.dark,
          themeMode: context.watch<ThemeProvider>().mode,
          locale: const Locale('it'),
          supportedLocales: const [Locale('it')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Ipovedenti: testi più grandi in tutta l'app.
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: context.watch<ThemeProvider>().lowVision ? 1.3 : 1,
            maxScaleFactor: 2,
            child: child!,
          ),
          home: const _SessionGate(),
        ),
      ),
    );
  }
}

/// Mostra la schermata giusta in base a quanto l'utente ha già completato.
class _SessionGate extends StatelessWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context) {
    final step = context.select<SessionProvider, SessionStep>((s) => s.step);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(
        key: ValueKey(step),
        child: switch (step) {
          SessionStep.loading => const _SplashScreen(),
          SessionStep.login => const LoginScreen(),
          SessionStep.privacy => const PrivacyScreen(),
          SessionStep.onboarding => const OnboardingScreen(),
          SessionStep.ready => const HomeScreen(),
        },
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: NightBackdrop(child: Center(child: AppIconImage(size: 120))),
  );
}
