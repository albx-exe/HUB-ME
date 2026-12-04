import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../models/post.dart';
import '../../providers/feed_provider.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_image.dart';
import '../feed/create_post_screen.dart';

/// "Le mie bozze": i post salvati ma non pubblicati. Li vede solo chi li ha
/// scritti; da qui si modificano, si pubblicano o si eliminano.
class DraftsScreen extends StatelessWidget {
  const DraftsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final drafts = context.watch<FeedProvider>().myDrafts;
    return Scaffold(
      appBar: AppBar(title: const Text('Le mie bozze')),
      body: drafts.isEmpty
          ? const EmptyState(
              icon: Icons.edit_note,
              title: 'Nessuna bozza',
              message:
                  'Quando crei un post puoi toccare "Salva come bozza" e '
                  'finirlo con calma.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: drafts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => DraftTile(draft: drafts[index]),
            ),
    );
  }
}

class DraftTile extends StatelessWidget {
  const DraftTile({super.key, required this.draft});

  final Post draft;

  void _edit(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => CreatePostScreen(draft: draft)),
  );

  Future<void> _publish(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (draft.description.trim().isEmpty) {
      _edit(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Aggiungi una descrizione per pubblicare.'),
        ),
      );
      return;
    }
    try {
      await context.read<FeedProvider>().publish(
        draft.copyWith(isDraft: false, createdAt: DateTime.now()),
      );
      messenger.showSnackBar(const SnackBar(content: Text('Post pubblicato')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Pubblicazione non riuscita, riprova.')),
      );
    }
  }

  Future<void> _delete(BuildContext context) async {
    final feed = context.read<FeedProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminare la bozza?'),
        content: const Text('Non si potrà recuperare.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirmed == true) await feed.delete(draft);
  }

  @override
  Widget build(BuildContext context) {
    final text = draft.description.trim();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _edit(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (draft.hasMedia)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox.square(
                        dimension: 64,
                        child: HubImage(draft.imageRef),
                      ),
                    )
                  else
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: context.warm.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.notes, color: context.warm),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text.isEmpty ? 'Bozza senza testo' : text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            'Salvata il ${formatDate(draft.createdAt)}',
                            ?draft.placeName,
                          ].join(' · '),
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => _delete(context),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Elimina'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _edit(context),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Modifica'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _publish(context),
                    icon: const Icon(Icons.send),
                    label: const Text('Pubblica'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
