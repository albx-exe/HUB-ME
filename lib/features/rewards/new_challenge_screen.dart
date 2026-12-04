import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/challenge.dart';
import '../../models/user_account.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/feed_provider.dart';
import '../../services/jsonbin_service.dart';
import '../../services/points_service.dart';
import '../../widgets/decor.dart';

/// Durate proposte per una sfida.
const challengeDurations = <(String, Duration)>[
  ('1 giorno', Duration(days: 1)),
  ('3 giorni', Duration(days: 3)),
  ('1 settimana', Duration(days: 7)),
  ('2 settimane', Duration(days: 14)),
  ('1 mese', Duration(days: 30)),
];

/// Crea una sfida: amici (solo amici reciproci), obiettivo, tappe, durata
/// e puntata.
class NewChallengeScreen extends StatefulWidget {
  const NewChallengeScreen({super.key});

  /// Tappe concordate al massimo.
  static const maxTargets = 10;

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  final Set<String> _friendIds = {};
  ChallengeGoal _goal = ChallengeGoal.places;
  final Map<String, ChallengeTarget> _targets = {};
  Duration _duration = const Duration(days: 7);
  int _stake = 10;
  String _query = '';
  bool _isSaving = false;

  int _maxStake(ChallengeProvider challenges, List<UserAccount> invited) =>
      PointsService.maxStakeFor(
        creatorAvailable: challenges.myAvailable,
        inviteesAvailable: invited.map(challenges.availableOf),
      );

  Future<void> _create(List<UserAccount> invited, int stake) async {
    final challenges = context.read<ChallengeProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);
    try {
      await challenges.create(
        goal: _goal,
        targets: _targets.values.toList(),
        friends: invited,
        stake: stake,
        duration: _duration,
      );
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            challenges.isShared
                ? 'Sfida lanciata! I tuoi amici riceveranno l’invito.'
                : 'Sfida salvata su questo telefono.',
          ),
        ),
      );
    } on JsonBinException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedProvider>();
    final challenges = context.watch<ChallengeProvider>();
    final catalog = context.watch<CatalogProvider>();
    final friends = feed.friends;
    final invited = friends.where((f) => _friendIds.contains(f.id)).toList();
    final maxStake = _maxStake(challenges, invited);
    final stake = _stake.clamp(0, maxStake);
    final now = challenges.now;
    final end = now.add(_duration);
    final query = _query.trim().toLowerCase();

    // Posti, oppure eventi che si svolgono durante la sfida.
    final options = switch (_goal) {
      ChallengeGoal.places => [
        for (final place in catalog.places)
          ChallengeTarget(place.id, place.fullName),
      ],
      ChallengeGoal.events => [
        for (final event in catalog.events)
          if (!event.endDate.isBefore(now) && event.startDate.isBefore(end))
            ChallengeTarget(event.id, event.title),
      ],
    }..sort((a, b) => a.title.compareTo(b.title));
    final visible = options
        .where((item) => item.title.toLowerCase().contains(query))
        .take(40)
        .toList();
    final canCreate = invited.isNotEmpty && _targets.isNotEmpty && !_isSaving;

    if (friends.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Nuova sfida')),
        body: const EmptyState(
          icon: Icons.handshake_outlined,
          title: 'Ti servono degli amici',
          message:
              'Si sfidano solo gli amici: persone che segui e che ti '
              'seguono. Cercale nel feed e seguitevi a vicenda.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Nuova sfida')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const SectionTitle(title: 'Chi sfidi', icon: Icons.group_outlined),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final friend in friends)
                FilterChip(
                  label: Text(
                    '${friend.displayName} · '
                    '${challenges.availableOf(friend)} pt',
                  ),
                  selected: _friendIds.contains(friend.id),
                  onSelected: (value) => setState(() {
                    if (value) {
                      _friendIds.add(friend.id);
                    } else {
                      _friendIds.remove(friend.id);
                    }
                  }),
                ),
            ],
          ),
          const SectionTitle(title: 'Obiettivo', icon: Icons.flag_outlined),
          SegmentedButton<ChallengeGoal>(
            segments: [
              for (final goal in ChallengeGoal.values)
                ButtonSegment(
                  value: goal,
                  label: Text(goal.label),
                  icon: Icon(goal.icon),
                ),
            ],
            selected: {_goal},
            onSelectionChanged: (value) => setState(() {
              _goal = value.first;
              _targets.clear();
            }),
          ),
          const SectionTitle(title: 'Durata', icon: Icons.timer_outlined),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, duration) in challengeDurations)
                FilterPill(
                  label: label,
                  selected: _duration == duration,
                  onTap: () => setState(() {
                    _duration = duration;
                    // Gli eventi scelti potrebbero non rientrare più.
                    if (_goal == ChallengeGoal.events) _targets.clear();
                  }),
                ),
            ],
          ),
          SectionTitle(
            title:
                'Tappe concordate (${_targets.length}/'
                '${NewChallengeScreen.maxTargets})',
            icon: _goal.icon,
            subtitle: _goal == ChallengeGoal.places
                ? 'Vince chi ne visita di più'
                : 'Solo eventi in corso durante la sfida',
          ),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: _goal == ChallengeGoal.places
                  ? 'Cerca un posto'
                  : 'Cerca un evento',
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _goal == ChallengeGoal.events
                    ? 'Nessun evento in questo periodo: prova una durata '
                          'più lunga.'
                    : 'Nessun posto trovato.',
                style: TextStyle(color: context.muted),
              ),
            ),
          for (final option in visible)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _targets.containsKey(option.id),
              title: Text(option.title),
              onChanged:
                  !_targets.containsKey(option.id) &&
                      _targets.length >= NewChallengeScreen.maxTargets
                  ? null
                  : (value) => setState(() {
                      if (value ?? false) {
                        _targets[option.id] = option;
                      } else {
                        _targets.remove(option.id);
                      }
                    }),
            ),
          SectionTitle(
            title: 'Puntata: $stake punti',
            icon: Icons.stars_rounded,
            subtitle: _stakeHint(challenges, invited, maxStake),
          ),
          Slider(
            value: stake.toDouble(),
            max: maxStake.toDouble().clamp(
              1,
              PointsService.maxStake.toDouble(),
            ),
            divisions: maxStake < 1 ? 1 : maxStake,
            label: '$stake',
            onChanged: maxStake < 1
                ? null
                : (value) => setState(() => _stake = value.round()),
          ),
          if (invited.isNotEmpty)
            Text(
              'In palio: ${stake * (invited.length + 1)} punti se accettano '
              'tutti. Chi vince prende il piatto, chi perde perde la puntata; '
              'a parità nessuno perde.',
              style: TextStyle(color: context.muted),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: canCreate ? () => _create(invited, stake) : null,
            icon: const Icon(Icons.send),
            label: Text(_isSaving ? 'Invio…' : 'Lancia la sfida'),
          ),
        ],
      ),
    );
  }

  /// Spiega da dove viene il limite della puntata.
  String _stakeHint(
    ChallengeProvider challenges,
    List<UserAccount> invited,
    int maxStake,
  ) {
    if (maxStake >= PointsService.maxStake) {
      return 'Massimo ${PointsService.maxStake} punti';
    }
    if (challenges.myAvailable == maxStake) {
      return 'Massimo $maxStake: sono i tuoi punti liberi';
    }
    final poorest = invited
        .where((friend) => challenges.availableOf(friend) == maxStake)
        .firstOrNull;
    return poorest == null
        ? 'Massimo $maxStake punti'
        : 'Massimo $maxStake: ${poorest.displayName} ha $maxStake punti '
              'liberi';
  }
}
