import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/hub_logo.dart';

/// Accesso con Google o in modalità Demo.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
    } on AuthException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _google() => _run(() async {
        final done = await context.read<SessionProvider>().signInWithGoogle();
        if (!done) _showMessage('Accesso non completato.');
      });

  Future<void> _guest() =>
      _run(() => context.read<SessionProvider>().signInAsGuest());

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final googleReady =
        context.read<SessionProvider>().auth.isGoogleAvailable;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.seaGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: constraints.maxHeight - 56),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: HubLogo()),
                    const SizedBox(height: 24),
                    Text(
                      AppConstants.appName,
                      textAlign: TextAlign.center,
                      style: text.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Messina, vista da chi la vive.',
                      textAlign: TextAlign.center,
                      style: text.titleMedium?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 56),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.strait,
                      ),
                      onPressed: _isBusy || !googleReady ? null : _google,
                      icon: const Icon(Icons.login),
                      label: Text(googleReady
                          ? 'Continua con Google'
                          : 'Google non configurato'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.citrus,
                        foregroundColor: AppColors.ink,
                      ),
                      onPressed: _isBusy ? null : _guest,
                      icon: const Icon(Icons.explore_outlined),
                      label: const Text('Entra in modalità Demo'),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 28,
                      child: _isBusy
                          ? const Center(
                              child: SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 3,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
