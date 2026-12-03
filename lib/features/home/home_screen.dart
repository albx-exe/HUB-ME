import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/decor.dart';
import '../adventure/adventure_screen.dart';
import '../events/events_screen.dart';
import '../feed/create_post_screen.dart';
import '../feed/feed_screen.dart';
import '../feed/post_card.dart';
import '../places/places_screen.dart';
import '../profile/profile_screen.dart';
import '../radar/radar_screen.dart';

/// Schermata principale: intestazione, sezione aperta e barra flottante con
/// il Radar Bussola al centro.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// 0 Feed, 1 Eventi, 2 Radar, 3 Posti, 4 Avventura.
  int _index = 0;

  /// Le sezioni si cambiano anche scorrendo con il dito.
  final _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() => _index = index);
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final isRadar = _index == 2;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        // L'intestazione a onda arriva fin sotto la barra di stato.
        top: isRadar,
        child: Column(
          children: [
            if (!isRadar) _Header(onOpen: _open),
            // Scorrendo a destra e a sinistra si cambia sezione. Le sezioni
            // fuori schermo non restano attive: uscendo dal radar i sensori
            // si spengono. Sul radar lo scorrimento è libero per la mappa.
            Expanded(
              child: PageView(
                controller: _pages,
                physics: isRadar
                    ? const NeverScrollableScrollPhysics()
                    : const PageScrollPhysics(),
                onPageChanged: (index) => setState(() => _index = index),
                children: const [
                  FeedScreen(),
                  EventsScreen(),
                  RadarScreen(),
                  PlacesScreen(),
                  AdventureScreen(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _FloatingBar(index: _index, onSelect: _select),
    );
  }
}

/// "HUB-ME" spaziato, saluto e azioni rapide.
class _Header extends StatelessWidget {
  const _Header({required this.onOpen});

  final void Function(Widget screen) onOpen;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 13) return 'Buongiorno';
    if (hour < 18) return 'Buon pomeriggio';
    return 'Buonasera';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    final themes = context.watch<ThemeProvider>();
    final firstName = user?.displayName.split(' ').first ?? '';
    final decorative = context.decorative;
    final onHeader = decorative ? Colors.white : context.ink;
    return CurvedHeader(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 10,
        16,
        decorative ? 34 : 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'H U B - M E',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    letterSpacing: 2,
                    color: onHeader,
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.waves,
                      size: 14,
                      color: decorative
                          ? AppColors.violetLight
                          : context.accent,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Messina in tasca',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: decorative
                              ? AppColors.violetLight
                              : context.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _greeting(),
                  style: TextStyle(
                    color: decorative ? Colors.white70 : context.muted,
                    fontSize: 14,
                  ),
                ),
                Text(
                  firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: onHeader),
                ),
              ],
            ),
          ),
          IconButton.filled(
            tooltip: 'Nuovo post',
            style: IconButton.styleFrom(
              backgroundColor: decorative
                  ? AppColors.citrus
                  : Theme.of(context).colorScheme.primary,
            ),
            onPressed: () => onOpen(const CreatePostScreen()),
            icon: Icon(
              Icons.add,
              color: decorative
                  ? Colors.white
                  : Theme.of(context).colorScheme.onPrimary,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: context.isDark ? 'Tema chiaro' : 'Tema scuro',
            style: IconButton.styleFrom(
              backgroundColor: decorative
                  ? Colors.white.withValues(alpha: 0.18)
                  : context.card,
              side: BorderSide(
                color: decorative ? Colors.white38 : context.outline,
              ),
            ),
            onPressed: () => themes.setMode(
              context.isDark ? ThemeMode.light : ThemeMode.dark,
            ),
            icon: Icon(
              context.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: decorative ? Colors.white : context.accent,
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Profilo',
            child: Tooltip(
              message: 'Profilo',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onOpen(const ProfileScreen()),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: decorative ? AppColors.sunsetGradient : null,
                    color: decorative ? null : context.ink,
                  ),
                  child: UserAvatar(
                    name: user?.displayName ?? '?',
                    photo: user?.photoUrl,
                    radius: 21,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra in basso sospesa, con il pulsante del Radar in rilievo.
class _FloatingBar extends StatelessWidget {
  const _FloatingBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = [
    (0, Icons.home_outlined, Icons.home_rounded, 'Feed'),
    (1, Icons.event_outlined, Icons.event, 'Eventi'),
    (3, Icons.place_outlined, Icons.place, 'Posti'),
    (4, Icons.hiking_outlined, Icons.hiking, 'Avventura'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget item((int, IconData, IconData, String) entry) {
      final (target, icon, selectedIcon, label) = entry;
      final isSelected = index == target;
      final color = isSelected ? context.accent : context.muted;
      return Expanded(
        child: Semantics(
          selected: isSelected,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onSelect(target),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              // Testi grandi (ipovedenti): la voce si riduce invece di
              // uscire dalla barra.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isSelected ? selectedIcon : icon, color: color),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: color,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 100,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 72,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              decoration: BoxDecoration(
                color: context.card.withValues(alpha: 0.97),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: context.outline),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  item(_items[0]),
                  item(_items[1]),
                  const SizedBox(width: 76),
                  item(_items[2]),
                  item(_items[3]),
                ],
              ),
            ),
            Positioned(
              top: 0,
              child: Semantics(
                button: true,
                selected: index == 2,
                label: 'Radar',
                child: Tooltip(
                  message: 'Radar Bussola',
                  child: GestureDetector(
                    onTap: () => onSelect(2),
                    child: Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.seaGradient,
                        border: Border.all(
                          color: index == 2 ? AppColors.citrus : Colors.white24,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.sea.withValues(alpha: 0.55),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.explore,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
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
