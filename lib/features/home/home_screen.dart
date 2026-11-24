import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../profile/profile_screen.dart';

/// Schermata principale con la barra di navigazione.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const _sections = [
    (Icons.home_outlined, Icons.home, 'Feed', 4),
    (Icons.event_outlined, Icons.event, 'Eventi', 5),
    (Icons.explore_outlined, Icons.explore, 'Radar', 4),
    (Icons.place_outlined, Icons.place, 'Posti', 5),
    (Icons.hiking_outlined, Icons.hiking, 'Avventura', 5),
  ];

  @override
  Widget build(BuildContext context) {
    final (_, icon, name, phase) = _sections[_index];
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppConstants.appName,
          style: TextStyle(
              color: AppColors.strait, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Profilo',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            ),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Center(
          key: ValueKey(_index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: AppColors.sea),
              const SizedBox(height: 16),
              Text(name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'In arrivo nella fase $phase',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          for (final (outlined, filled, label, _) in _sections)
            NavigationDestination(
              icon: Icon(outlined),
              selectedIcon: Icon(filled, color: AppColors.strait),
              label: label,
            ),
        ],
      ),
    );
  }
}
