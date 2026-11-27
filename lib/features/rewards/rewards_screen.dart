import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/rewards_service.dart';

/// Visite verificate e premi sbloccati.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    final visits = user.visits.length;
    final next = RewardsService.next(visits);
    return Scaffold(
      appBar: AppBar(title: const Text('Premi')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.seaGradient,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$visits',
                  style: const TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  visits == 1 ? 'posto visitato' : 'posti visitati',
                  style: const TextStyle(color: Colors.white),
                ),
                if (next != null) ...[
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: visits / next.visits,
                    minHeight: 8,
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ancora ${next.visits - visits} per “${next.title}”',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Apri la scheda di un posto e tocca “Sono qui” quando ci sei: il '
            'GPS verifica che tu sia a meno di '
            '${RewardsService.checkInRadiusMeters.round()} m.',
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 16),
          for (final reward in RewardsService.rewards)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: IconBubble(
                    visits >= reward.visits
                        ? Icons.workspace_premium
                        : Icons.lock_outline,
                    color: visits >= reward.visits
                        ? AppColors.citrus
                        : context.muted,
                  ),
                  title: Text(
                    '${reward.title} · ${reward.visits} visite',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    visits >= reward.visits
                        ? '${reward.description}\nCodice: '
                              '${RewardsService.couponCode(user.id, reward)}'
                        : reward.description,
                  ),
                ),
              ),
            ),
          Text(
            'Prototipo: i premi sono esempi da concordare con gli esercenti.',
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
        ],
      ),
    );
  }
}
