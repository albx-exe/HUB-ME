import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/points_service.dart';
import '../../services/rewards_service.dart';
import '../../widgets/decor.dart';
import 'challenges_screen.dart';

/// "Punti e sconti": saldo, come si guadagnano, traguardi e codici sconto.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  @override
  void initState() {
    super.initState();
    // Le sfide decise cambiano il saldo.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ChallengeProvider>().load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    final challenges = context.watch<ChallengeProvider>();
    if (user == null) return const Scaffold();
    final points = challenges.balanceOf(user);
    final locked = challenges.myLocked;
    final next = PointsService.next(points);
    return Scaffold(
      appBar: AppBar(title: const Text('Punti e sconti')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _PointsCard(points: points, locked: locked, next: next),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ChallengesScreen()),
            ),
            icon: const Icon(Icons.emoji_events_outlined),
            label: Text(
              challenges.invitations.isEmpty
                  ? 'Sfida i tuoi amici'
                  : 'Sfide · ${challenges.invitations.length} inviti',
            ),
          ),
          const SectionTitle(title: 'Come guadagnarli', icon: Icons.add_task),
          _HowTo(
            icon: Icons.event_available,
            title: '+${PointsService.eventPoints} per ogni evento',
            text:
                'Tocca "Sono qui: partecipo" nella scheda dell’evento mentre '
                'è in corso e sei sul posto.',
          ),
          _HowTo(
            icon: Icons.hiking,
            title:
                '+${PointsService.adventurePlacePoints} per ogni posto del '
                'Programma Avventura',
            text:
                'Aggiungi il posto a un’avventura, poi tocca "Sono qui" '
                'quando arrivi: il GPS verifica che sei entro '
                '${RewardsService.checkInRadiusMeters.round()} m.',
          ),
          _HowTo(
            icon: Icons.emoji_events_outlined,
            title: 'Vinci le sfide',
            text:
                'Chi vince prende i punti puntati dagli altri; chi perde '
                'perde la sua puntata.',
          ),
          const SectionTitle(title: 'Sconti', icon: Icons.local_offer_outlined),
          for (final discount in PointsService.discounts)
            _DiscountTile(
              discount: discount,
              unlocked: points >= discount.points,
              userId: user.id,
            ),
          const SizedBox(height: 8),
          Text(
            'Gli sconti sono esempi del prototipo: vanno concordati con '
            'esercenti reali. Se il saldo scende sotto un traguardo, i suoi '
            'codici tornano bloccati.',
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({
    required this.points,
    required this.locked,
    required this.next,
  });

  final int points;
  final int locked;
  final Discount? next;

  @override
  Widget build(BuildContext context) {
    final decorative = context.decorative;
    final foreground = decorative
        ? Colors.white
        : Theme.of(context).colorScheme.onSurface;
    final next = this.next;
    return Semantics(
      label:
          '$points punti su ${PointsService.maxPoints}. '
          '${next == null ? 'Tutti gli sconti sbloccati.' : 'Ancora ${next.points - points} per il prossimo sconto.'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: decorative ? AppColors.violetGradient : null,
          color: decorative ? null : context.card,
          border: decorative ? null : Border.all(color: context.outline),
          borderRadius: BorderRadius.circular(26),
          boxShadow: softShadow(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$points',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: foreground,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10, left: 6),
                  child: Text(
                    '/ ${PointsService.maxPoints} punti',
                    style: TextStyle(color: foreground, fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: points / PointsService.maxPoints,
                minHeight: 10,
                color: foreground,
                backgroundColor: foreground.withValues(alpha: 0.25),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              next == null
                  ? 'Hai sbloccato tutti gli sconti!'
                  : 'Ancora ${next.points - points} punti per '
                        '“${next.title}”',
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
            if (locked > 0)
              Text(
                '$locked punti puntati in sfide in corso',
                style: TextStyle(color: foreground.withValues(alpha: 0.9)),
              ),
          ],
        ),
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: context.warm),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: Text(text),
  );
}

class _DiscountTile extends StatelessWidget {
  const _DiscountTile({
    required this.discount,
    required this.unlocked,
    required this.userId,
  });

  final Discount discount;
  final bool unlocked;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final codes = PointsService.couponCodes(userId, discount);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  unlocked ? Icons.lock_open : Icons.lock_outline,
                  color: unlocked ? context.warm : context.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${discount.title} · ${discount.points} punti',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                HubPill(
                  label: discount.count == 1
                      ? '1 sconto'
                      : '${discount.count} sconti',
                  dense: true,
                  color: unlocked ? context.warm : context.muted,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(discount.description),
            if (unlocked)
              for (final code in codes)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SelectableText(
                    'Codice: $code',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
