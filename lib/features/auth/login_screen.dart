import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/hub_logo.dart';

/// Schermata iniziale: icona, titolo grande e accesso con Google.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isBusy = false;

  Future<void> _google() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isBusy = true);
    try {
      final done = await context.read<SessionProvider>().signInWithGoogle();
      if (!done) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Accesso non completato.')),
        );
      }
    } on AuthException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final googleReady = context.read<SessionProvider>().auth.isGoogleAvailable;
    const thin = TextStyle(
      fontFamily: 'Sora',
      fontSize: 40,
      height: 1.1,
      fontWeight: FontWeight.w300,
      color: Colors.white,
    );
    return Scaffold(
      body: NightBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            // Su schermi bassi si scorre invece di tagliare il contenuto.
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 52),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Align(
                        alignment: Alignment.topRight,
                        child: AppIconImage(size: 92),
                      ),
                      const Spacer(),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('SCOPRI,', style: thin),
                            const Text('CONDIVIDI &', style: thin),
                            ShaderMask(
                              shaderCallback: (rect) => const LinearGradient(
                                colors: [
                                  Color(0xFF6EA8FF),
                                  AppColors.violetLight,
                                ],
                              ).createShader(rect),
                              child: const Text(
                                'VIVI MESSINA',
                                style: TextStyle(
                                  fontFamily: 'Sora',
                                  fontSize: 40,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 12),
                      const Text(
                        'Hub-ME è il social di Messina e provincia: luoghi, eventi, '
                        'autobus ATM e il Radar Bussola per scoprire cosa hai '
                        'intorno.',
                        style: TextStyle(color: Colors.white70, height: 1.45),
                      ),
                      const Spacer(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _PillButton(
                          label: _isBusy
                              ? 'Accesso…'
                              : googleReady
                              ? 'Accedi con Google'
                              : 'Google non configurato',
                          onPressed: _isBusy || !googleReady ? null : _google,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pulsante a pillola con freccia in un cerchio, come nel template.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? 0.6 : 1,
    child: Material(
      color: Colors.transparent,
      shape: const StadiumBorder(side: BorderSide(color: Colors.white24)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 6, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.seaGradient,
                ),
                child: const Icon(Icons.north_east, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
