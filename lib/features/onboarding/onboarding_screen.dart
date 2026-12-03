import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/interest.dart';
import '../../providers/session_provider.dart';
import 'user_type_screen.dart';

const _categoryIcons = {
  InterestCategory.cultura: Icons.palette,
  InterestCategory.tecnologia: Icons.memory,
  InterestCategory.artigianato: Icons.handyman,
  InterestCategory.gusto: Icons.restaurant,
  InterestCategory.natura: Icons.beach_access,
  InterestCategory.sport: Icons.directions_run,
  InterestCategory.svago: Icons.music_note,
  InterestCategory.societa: Icons.groups,
  InterestCategory.spiritualita: Icons.self_improvement,
  InterestCategory.personali: Icons.star,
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
  final _search = TextEditingController();
  bool _isSaving = false;

  /// Primo accesso: prima si sceglie tra messinese e turista.
  late bool _askType =
      !widget.isEditing &&
      context.read<SessionProvider>().user?.userType == null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(Interest interest) => setState(() {
    if (!_selected.remove(interest)) _selected.add(interest);
  });

  void _addCustom() {
    final interest = Interest.custom(_search.text);
    if (interest == null) return;
    setState(() => _selected.add(interest));
    _search.clear();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    // Presi ora: dopo il salvataggio questa schermata può non esserci più.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final synced = await context.read<SessionProvider>().saveInterests({
      ..._selected,
    });
    if (!synced) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Interessi salvati sul telefono: li invieremo appena '
            'il database sarà raggiungibile.',
          ),
        ),
      );
    }
    if (widget.isEditing && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_askType) {
      return UserTypeScreen(onDone: () => setState(() => _askType = false));
    }
    final text = Theme.of(context).textTheme;
    final query = _search.text.trim().toLowerCase();
    final customSelected = _selected
        .where((interest) => interest.isCustom)
        .toList();
    List<Interest> inCategory(InterestCategory category) =>
        (category == InterestCategory.personali
                ? customSelected
                : Interest.values.where(
                    (interest) => interest.category == category,
                  ))
            .where((interest) => interest.label.toLowerCase().contains(query))
            .toList();
    final isInCatalog = [
      ...Interest.values,
      ...customSelected,
    ].any((interest) => interest.label.toLowerCase() == query);

    return Scaffold(
      appBar: widget.isEditing
          ? AppBar(title: const Text('I tuoi interessi'))
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                children: [
                  Text(
                    'Cosa ti piace?',
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Scegli almeno un interesse, oppure scrivine uno tuo.',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    maxLength: 30,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addCustom(),
                    decoration: const InputDecoration(
                      hintText: 'Cerca o aggiungi un interesse',
                      prefixIcon: Icon(Icons.search),
                      counterText: '',
                    ),
                  ),
                  if (query.isNotEmpty && !isInCatalog)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: OutlinedButton.icon(
                        onPressed: _addCustom,
                        icon: const Icon(Icons.add),
                        label: Text(
                          'Aggiungi “${_search.text.trim()}”',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  for (final category in InterestCategory.values)
                    if (inCategory(category) case final items
                        when items.isNotEmpty)
                      _CategorySection(
                        category: category,
                        items: items,
                        selected: _selected,
                        onToggle: _toggle,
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
                  child: Text(
                    _isSaving
                        ? 'Salvataggio…'
                        : widget.isEditing
                        ? 'Salva'
                        : 'Inizia a esplorare',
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

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.category,
    required this.items,
    required this.selected,
    required this.onToggle,
  });

  final InterestCategory category;
  final List<Interest> items;
  final Set<Interest> selected;
  final ValueChanged<Interest> onToggle;

  @override
  Widget build(BuildContext context) {
    final isPrivate = items.first.isPrivate;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_categoryIcons[category], size: 20, color: AppColors.sea),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          if (isPrivate)
            Text(
              'Per la tua privacy questi restano solo su questo telefono.',
              style: TextStyle(fontSize: 12, color: context.muted),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final interest in items)
                _InterestChip(
                  interest: interest,
                  isSelected: selected.contains(interest),
                  onTap: () => onToggle(interest),
                ),
            ],
          ),
        ],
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
  Widget build(BuildContext context) => FilterChip(
    selected: isSelected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    label: Text(interest.label),
    labelStyle: TextStyle(
      color: isSelected ? Colors.white : context.ink,
      fontWeight: FontWeight.w600,
    ),
    selectedColor: AppColors.strait,
  );
}
