import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/session_provider.dart';
import '../../widgets/decor.dart';

/// "Chi sei?": messinese o turista. Al primo accesso apre l'onboarding;
/// dal profilo o dal banner della Home permette di cambiare la scelta.
class UserTypeScreen extends StatefulWidget {
  const UserTypeScreen({super.key, this.onDone});

  /// Primo accesso: chiamato dopo il salvataggio. Se null la schermata è
  /// stata aperta come pagina e si chiude da sola.
  final VoidCallback? onDone;

  @override
  State<UserTypeScreen> createState() => _UserTypeScreenState();
}

class _UserTypeScreenState extends State<UserTypeScreen> {
  late UserType? _selected = context.read<SessionProvider>().user?.userType;
  bool _isSaving = false;

  Future<void> _save() async {
    final type = _selected;
    if (type == null) return;
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final synced = await context.read<SessionProvider>().setUserType(type);
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!synced) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Scelta salvata sul telefono: la invieremo appena il database '
            'sarà raggiungibile.',
          ),
        ),
      );
    }
    final onDone = widget.onDone;
    if (onDone != null) {
      onDone();
    } else {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isPage = widget.onDone == null;
    return Scaffold(
      appBar: isPage ? AppBar(title: const Text('Chi sei?')) : null,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                children: [
                  Text(
                    'Chi sei?',
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Così Hub-ME ti mostra i consigli giusti. Puoi '
                    'cambiare idea quando vuoi dal profilo.',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 20),
                  UserTypeCard(
                    type: UserType.messinese,
                    title: 'Messinese',
                    subtitle: 'Locale',
                    description:
                        'Conosco il territorio e voglio consigliare i miei '
                        'posti del cuore.',
                    icon: Icons.home_work_rounded,
                    satellites: const [
                      Icons.favorite,
                      Icons.restaurant,
                      Icons.sailing,
                    ],
                    gradient: AppColors.sunsetGradient,
                    selected: _selected == UserType.messinese,
                    onTap: () => setState(() => _selected = UserType.messinese),
                  ),
                  const SizedBox(height: 14),
                  UserTypeCard(
                    type: UserType.turista,
                    title: 'Turista',
                    subtitle: 'Visitatore',
                    description:
                        'Voglio scoprire Messina e provincia come un vero '
                        'locale.',
                    icon: Icons.luggage_rounded,
                    satellites: const [
                      Icons.photo_camera,
                      Icons.map,
                      Icons.wb_sunny,
                    ],
                    gradient: AppColors.seaGradient,
                    selected: _selected == UserType.turista,
                    onTap: () => setState(() => _selected = UserType.turista),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selected == null || _isSaving ? null : _save,
                  child: Text(
                    _isSaving
                        ? 'Salvataggio…'
                        : isPage
                        ? 'Salva'
                        : 'Continua',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Card illustrata della scelta: illustrazione composta da icone, testo e
/// stato selezionato animato.
class UserTypeCard extends StatelessWidget {
  const UserTypeCard({
    super.key,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.satellites,
    required this.gradient,
    required this.selected,
    required this.onTap,
  });

  final UserType type;
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final List<IconData> satellites;
  final Gradient gradient;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final scheme = Theme.of(context).colorScheme;
    final foreground = decorative ? Colors.white : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $subtitle. $description',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1 : 0.97,
          duration: const Duration(milliseconds: 220),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: decorative ? gradient : null,
              color: decorative ? null : Colors.black,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: selected
                    ? (decorative ? Colors.white : scheme.primary)
                    : (decorative ? Colors.transparent : scheme.outlineVariant),
                width: selected ? 4 : 2,
              ),
              boxShadow: selected ? softShadow(context) : null,
            ),
            child: Row(
              children: [
                _Illustration(
                  icon: icon,
                  satellites: satellites,
                  color: foreground,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontFamily: 'Sora',
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                                color: foreground,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedOpacity(
                            opacity: selected ? 1 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              Icons.check_circle,
                              color: decorative ? Colors.white : scheme.primary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: foreground.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(description, style: TextStyle(color: foreground)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({
    required this.icon,
    required this.satellites,
    required this.color,
  });

  final IconData icon;
  final List<IconData> satellites;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 86,
    child: Stack(
      children: [
        Center(
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.16),
              border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
            ),
            child: Icon(icon, color: color, size: 34),
          ),
        ),
        for (final (index, satellite) in satellites.indexed)
          Align(
            alignment: const [
              Alignment.topRight,
              Alignment.bottomLeft,
              Alignment.bottomRight,
            ][index % 3],
            child: Icon(satellite, size: 18, color: color),
          ),
      ],
    ),
  );
}
