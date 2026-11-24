import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../feed/create_post_screen.dart';
import '../feed/feed_screen.dart';
import '../profile/profile_screen.dart';
import '../radar/radar_screen.dart';

/// Schermata principale con la barra di navigazione.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const _sections = [
    (Icons.home_outlined, Icons.home, 'Feed'),
    (Icons.event_outlined, Icons.event, 'Eventi'),
    (Icons.explore_outlined, Icons.explore, 'Radar'),
    (Icons.place_outlined, Icons.place, 'Posti'),
    (Icons.hiking_outlined, Icons.hiking, 'Avventura'),
  ];

  void _open(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  @override
  Widget build(BuildContext context) {
    final (_, icon, name) = _sections[_index];
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppConstants.appName,
          style:
              TextStyle(color: AppColors.strait, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Nuovo post',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: () => _open(const CreatePostScreen()),
          ),
          IconButton(
            tooltip: 'Profilo',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => _open(const ProfileScreen()),
          ),
        ],
      ),
      // Si costruisce solo la sezione aperta: uscendo dal radar i sensori si
      // spengono.
      body: switch (_index) {
        0 => const FeedScreen(),
        2 => const RadarScreen(),
        _ => _ComingSoon(icon: icon, name: name),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          for (final (outlined, filled, label) in _sections)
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

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.name});

  final IconData icon;
  final String name;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: AppColors.sea),
            const SizedBox(height: 16),
            Text(name, style: Theme.of(context).textTheme.headlineSmall),
            const Text('In arrivo nella fase 5'),
          ],
        ),
      );
}
