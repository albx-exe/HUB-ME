import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/interest.dart';
import '../../providers/session_provider.dart';

const interestIcons = {
  Interest.gastronomia: Icons.restaurant,
  Interest.cultura: Icons.account_balance,
  Interest.mare: Icons.beach_access,
  Interest.informatica: Icons.computer,
  Interest.luoghiDiCulto: Icons.church,
  Interest.movida: Icons.nightlife,
  Interest.natura: Icons.park,
  Interest.sport: Icons.directions_run,
  Interest.musica: Icons.music_note,
};

/// Scelta degli interessi, al primo accesso o in modifica dal profilo.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.isEditing = false});

  final bool isEditing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final Set<Interest> _selected = {
    ...?context.read<SessionProvider>().user?.interests,
  };
  bool _isSaving = false;

  Future<void> _save() async {
    setState(() => _isSaving = true);
    // Presi ora: dopo il salvataggio questa schermata può non esserci più.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final synced =
        await context.read<SessionProvider>().saveInterests({..._selected});
    if (!synced) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Interessi salvati sul telefono: li invieremo appena '
            'il database sarà raggiungibile.'),
      ));
    }
    if (widget.isEditing && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: widget.isEditing
          ? AppBar(title: const Text('I tuoi interessi'))
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Cosa ti piace?',
                    style: text.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scegli almeno un interesse: lo useremo per consigliarti '
                    'luoghi ed eventi.',
                    style: text.bodyLarge
                        ?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final interest in Interest.values)
                        _InterestChip(
                          interest: interest,
                          isSelected: _selected.contains(interest),
                          onTap: () => setState(() {
                            if (!_selected.remove(interest)) {
                              _selected.add(interest);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selected.isEmpty || _isSaving ? null : _save,
                  child: Text(_isSaving
                      ? 'Salvataggio…'
                      : widget.isEditing
                          ? 'Salva'
                          : 'Inizia a esplorare'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InterestChip extends StatelessWidget {
  const _InterestChip({
    required this.interest,
    required this.isSelected,
    required this.onTap,
  });

  final Interest interest;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? Colors.white : AppColors.ink;
    return FilterChip(
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      avatar: Icon(interestIcons[interest], size: 20, color: color),
      label: Text(interest.label),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      backgroundColor: Colors.white,
      selectedColor: AppColors.strait,
      side: BorderSide(
          color: isSelected ? AppColors.strait : AppColors.outline),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    );
  }
}
