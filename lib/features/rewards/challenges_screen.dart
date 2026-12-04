import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/challenge.dart';
import '../../models/user_account.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/points_service.dart';
import '../../widgets/decor.dart';
import 'new_challenge_screen.dart';

/// Esegue un'azione sulle sfide mostrando l'eventuale errore.
Future<bool> _tryChallenge(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on JsonBinException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return false;
  }
}

/// "Sfida i tuoi amici": inviti, sfide in corso e concluse.
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final feed = context.read<FeedProvider>();
    await Future.wait([context.read<ChallengeProvider>().load(), feed.load()]);
  }

  @override
  Widget build(BuildContext context) {
    final challenges = context.watch<ChallengeProvider>();
    final me = context.select<SessionProvider, String?>((s) => s.user?.id);
    final now = challenges.now;
    final mine = challenges.mine;
    final invitations = challenges.invitations;
    final running = mine
        .where(
          (item) =>
              !item.isOverAt(now) &&
              item.statusOf(me ?? '') == ParticipantStatus.accepted,
        )
        .toList();
    final toSettle = mine.where((item) => item.canSettleAt(now)).toList();
    final finished = mine
        .where(
          (item) =>
              item.isSettled ||
              (item.isOverAt(now) && item.accepted.length < 2),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Sfide tra amici')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const NewChallengeScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuova sfida'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _BalanceStrip(
              available: challenges.myAvailable,
              locked: challenges.myLocked,
            ),
            if (!challenges.isShared)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Le sfide sono salvate solo su questo telefono: gli amici '
                  'non riceveranno l’invito finché non è configurato il '
                  'database delle sfide.',
                  style: TextStyle(color: context.muted),
                ),
              ),
            if (challenges.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  challenges.error!,
                  style: TextStyle(color: context.alert),
                ),
              ),
            if (challenges.isLoading && mine.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (mine.isEmpty)
              const EmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'Nessuna sfida',
                message:
                    'Scegli degli amici, i posti o gli eventi da fare e '
                    'quanti punti puntare: vince chi ne fa di più.',
                satellites: [Icons.place, Icons.event],
                compact: true,
              ),
            if (invitations.isNotEmpty) ...[
              const SectionTitle(title: 'Inviti', icon: Icons.mail_outline),
              for (final item in invitations) ChallengeTile(item, invite: true),
            ],
            if (toSettle.isNotEmpty) ...[
              const SectionTitle(
                title: 'Da decidere',
                icon: Icons.gavel_outlined,
                subtitle: 'Il tempo è scaduto: decreta il vincitore',
              ),
              for (final item in toSettle) ChallengeTile(item),
            ],
            if (running.isNotEmpty) ...[
              const SectionTitle(title: 'In corso', icon: Icons.timer_outlined),
              for (final item in running) ChallengeTile(item),
            ],
            if (finished.isNotEmpty) ...[
              const SectionTitle(title: 'Concluse', icon: Icons.history),
              for (final item in finished) ChallengeTile(item),
            ],
          ],
        ),
      ),
    );
  }
}

class _BalanceStrip extends StatelessWidget {
  const _BalanceStrip({required this.available, required this.locked});

  final int available;
  final int locked;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(Icons.stars_rounded, color: context.warm, size: 32),
      title: Text(
        '$available punti liberi',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        locked == 0
            ? 'Puntata massima per sfida: ${PointsService.maxStake}'
            : '$locked già puntati in sfide in corso',
      ),
    ),
  );
}

/// Riga di una sfida; per gli inviti mostra Accetta e Rifiuta.
class ChallengeTile extends StatelessWidget {
  const ChallengeTile(this.challenge, {super.key, this.invite = false});

  final Challenge challenge;
  final bool invite;

  @override
  Widget build(BuildContext context) {
    final me = context.read<SessionProvider>().user?.id ?? '';
    final net = challenge.netFor(me);
    final others = challenge.participants
        .where((item) => item.id != me)
        .map((item) => item.name)
        .join(', ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ChallengeDetailScreen(id: challenge.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(challenge.goal.icon, color: context.warm),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      challenge.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  HubPill(
                    label: '${challenge.stake} pt',
                    icon: Icons.stars_rounded,
                    dense: true,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                invite
                    ? '${challenge.creatorName} ti sfida · '
                          'fino al ${formatDate(challenge.endDate)}'
                    : 'Con $others · fino al ${formatDate(challenge.endDate)}',
                style: TextStyle(color: context.muted),
              ),
              if (challenge.isSettled)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    net > 0
                        ? 'Hai vinto: +$net punti'
                        : net < 0
                        ? 'Hai perso: $net punti'
                        : challenge.winners.isEmpty
                        ? 'Pareggio: nessuno perde punti'
                        : 'Conclusa',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: net < 0 ? context.alert : context.warm,
                    ),
                  ),
                ),
              if (invite) ...[
                const SizedBox(height: 8),
                _InviteActions(challenge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InviteActions extends StatelessWidget {
  const _InviteActions(this.challenge);

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final challenges = context.read<ChallengeProvider>();
    return Wrap(
      spacing: 8,
      alignment: WrapAlignment.end,
      children: [
        OutlinedButton(
          onPressed: () => _tryChallenge(
            context,
            () => challenges.respond(challenge, accept: false),
          ),
          child: const Text('Rifiuta'),
        ),
        FilledButton(
          onPressed: () => _tryChallenge(
            context,
            () => challenges.respond(challenge, accept: true),
          ),
          child: Text('Accetta (${challenge.stake} pt)'),
        ),
      ],
    );
  }
}

/// Dettaglio: regole, classifica in tempo reale, tappe e decisione del
/// vincitore.
class ChallengeDetailScreen extends StatefulWidget {
  const ChallengeDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  bool _isWorking = false;

  Future<void> _refresh() async {
    final feed = context.read<FeedProvider>();
    await Future.wait([context.read<ChallengeProvider>().load(), feed.load()]);
  }

  UserAccount? _profile(String id) {
    final me = context.read<SessionProvider>().user;
    return id == me?.id ? me : context.read<FeedProvider>().userById(id);
  }

  Future<void> _settle(Challenge challenge) async {
    setState(() => _isWorking = true);
    final challenges = context.read<ChallengeProvider>();
    // Profili aggiornati: i check-in degli amici arrivano dal database.
    await context.read<FeedProvider>().load();
    if (!mounted) return;
    final profiles = <String, UserAccount>{
      for (final participant in challenge.accepted)
        participant.id: ?_profile(participant.id),
    };
    await _tryChallenge(context, () => challenges.settle(challenge, profiles));
    if (mounted) setState(() => _isWorking = false);
  }

  Future<void> _cancel(Challenge challenge) async {
    final navigator = Navigator.of(context);
    final challenges = context.read<ChallengeProvider>();
    if (await _tryChallenge(context, () => challenges.cancel(challenge))) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final challenges = context.watch<ChallengeProvider>();
    context.watch<FeedProvider>();
    final me = context.watch<SessionProvider>().user;
    final challenge = challenges.byId(widget.id);
    if (challenge == null || me == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Sfida non trovata',
        ),
      );
    }
    final now = challenges.now;
    final myStatus = challenge.statusOf(me.id);
    final winners = challenge.winners;
    int scoreOf(String id) => challenge.isSettled
        ? challenge.scores[id] ?? 0
        : switch (_profile(id)) {
            final profile? => PointsService.scoreFor(challenge, profile),
            null => 0,
          };
    final ranking = [...challenge.participants]
      ..sort((a, b) => scoreOf(b.id).compareTo(scoreOf(a.id)));
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sfida'),
        actions: [
          IconButton(
            tooltip: 'Aggiorna',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            challenge.title,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Dal ${formatDate(challenge.startDate)} al '
            '${formatDate(challenge.endDate)} · lanciata da '
            '${challenge.creatorName}',
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              HubPill(
                label: 'Puntata ${challenge.stake} pt a testa',
                icon: Icons.stars_rounded,
              ),
              HubPill(
                label: 'In palio ${challenge.pot} pt',
                icon: Icons.emoji_events_outlined,
              ),
              HubPill(
                label: challenge.isSettled
                    ? 'Conclusa'
                    : challenge.isOverAt(now)
                    ? 'Tempo scaduto'
                    : 'In corso',
                icon: Icons.timer_outlined,
              ),
            ],
          ),
          if (myStatus == ParticipantStatus.invited &&
              !challenge.isOverAt(now)) ...[
            const SizedBox(height: 16),
            _InviteActions(challenge),
          ],
          SectionTitle(
            title: challenge.isSettled ? 'Risultato' : 'Classifica',
            icon: Icons.leaderboard_outlined,
            subtitle: challenge.isSettled
                ? (winners.isEmpty
                      ? 'Pareggio: nessuno vince o perde punti'
                      : null)
                : 'Tappe fatte finora (aggiorna per i dati degli amici)',
          ),
          for (final participant in ranking)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: winners.contains(participant.id)
                    ? context.warm
                    : context.outline,
                foregroundColor: Colors.white,
                child: winners.contains(participant.id)
                    ? const Icon(Icons.emoji_events)
                    : Text(
                        participant.name.isEmpty
                            ? '?'
                            : participant.name[0].toUpperCase(),
                      ),
              ),
              title: Text(
                participant.id == me.id
                    ? '${participant.name} (tu)'
                    : participant.name,
              ),
              subtitle: Text(
                participant.status == ParticipantStatus.accepted
                    ? challenge.isSettled
                          ? _netLabel(challenge.netFor(participant.id))
                          : 'Partecipa'
                    : participant.status.label,
              ),
              trailing: participant.status == ParticipantStatus.accepted
                  ? Text(
                      '${scoreOf(participant.id)}/${challenge.targets.length}',
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : null,
            ),
          SectionTitle(
            title: 'Tappe concordate',
            icon: challenge.goal.icon,
            subtitle: challenge.goal == ChallengeGoal.places
                ? 'Conta il "Sono qui" nella scheda del posto'
                : 'Conta il "Sono qui: partecipo" durante l’evento',
          ),
          for (final target in challenge.targets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                PointsService.hasDone(challenge, me, target.id)
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: PointsService.hasDone(challenge, me, target.id)
                    ? context.warm
                    : context.muted,
              ),
              title: Text(target.title),
            ),
          const SizedBox(height: 20),
          if (challenge.canSettleAt(now) &&
              myStatus == ParticipantStatus.accepted)
            FilledButton.icon(
              onPressed: _isWorking ? null : () => _settle(challenge),
              icon: const Icon(Icons.gavel),
              label: Text(
                _isWorking ? 'Conto le tappe…' : 'Decreta il vincitore',
              ),
            ),
          if (!challenge.isSettled &&
              challenge.creatorId == me.id &&
              challenge.accepted.length < 2)
            TextButton.icon(
              onPressed: () => _cancel(challenge),
              icon: const Icon(Icons.close),
              label: const Text('Annulla la sfida'),
            ),
        ],
      ),
    );
  }

  static String _netLabel(int net) => net > 0
      ? 'Vince +$net punti'
      : net < 0
      ? 'Perde ${-net} punti'
      : 'Nessun punto perso';
}
