import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/privacy/privacy_screen.dart';
import 'providers/session_provider.dart';
import 'services/auth_service.dart';
import 'services/jsonbin_service.dart';
import 'widgets/hub_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final session = SessionProvider(
    auth: AuthService(),
    database: JsonBinService(),
  );
  runApp(HubMeApp(session: session));
  session.restore();
}

class HubMeApp extends StatelessWidget {
  const HubMeApp({super.key, required this.session});

  final SessionProvider session;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: session,
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const _SessionGate(),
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
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: AppColors.seaGradient),
          alignment: Alignment.center,
          child: const HubLogo(),
        ),
      );
}
