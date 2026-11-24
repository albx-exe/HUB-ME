import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../models/place.dart';
import '../../models/post.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/groq_service.dart';
import '../../services/jsonbin_service.dart';
import '../../widgets/hub_image.dart';

/// Creazione di un post con luogo suggerito e hashtag AI.
class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _description = TextEditingController();
  final _url = TextEditingController();
  final _tag = TextEditingController();

  Place? _place;
  String _imageRef = HubImage.cards.keys.first;
  List<String> _suggestions = [];
  final Set<String> _hashtags = {};
  bool _suggestedByAi = false;
  bool _isSuggesting = false;
  bool _isPublishing = false;

  @override
  void dispose() {
    _description.dispose();
    _url.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _selectPlace(Place place) => setState(() {
        final oldPhoto = _place?.imageRef;
        _place = place;
        // Si propone la foto del luogo, se non ne è già stata scelta un'altra.
        if (_imageRef.startsWith('card:') || _imageRef == oldPhoto) {
          _imageRef = place.imageRef ?? HubImage.cards.keys.first;
        }
      });

  Future<void> _suggest() async {
    final text = _description.text.trim();
    if (text.isEmpty && _place == null) {
      _show('Scrivi una descrizione o scegli un luogo.');
      return;
    }
    setState(() => _isSuggesting = true);
    final result = await context.read<GroqService>().suggestHashtags(
          description: text,
          placeName: _place?.fullName,
        );
    if (!mounted) return;
    setState(() {
      _isSuggesting = false;
      _suggestions = result.value;
      _suggestedByAi = result.isAi;
    });
  }

  void _addTag() {
    final tags = GroqService.cleanHashtags([_tag.text]);
    if (tags.isEmpty) return;
    setState(() => _hashtags.add(tags.first));
    _tag.clear();
  }

  void _useUrl() {
    final uri = Uri.tryParse(_url.text.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      _show('Inserisci un indirizzo https valido.');
      return;
    }
    setState(() => _imageRef = uri.toString());
  }

  Future<void> _publish() async {
    final user = context.read<SessionProvider>().user;
    final text = _description.text.trim();
    if (user == null) return;
    if (text.isEmpty) {
      _show('Scrivi una descrizione.');
      return;
    }
    final place = _place;
    final navigator = Navigator.of(context);
    setState(() => _isPublishing = true);
    try {
      await context.read<FeedProvider>().publish(Post(
            id: const Uuid().v4(),
            authorId: user.id,
            authorName: user.displayName,
            authorPhotoUrl: user.photoUrl,
            imageRef: _imageRef,
            imageCredit: place != null && _imageRef == place.imageRef
                ? place.imageCredit
                : null,
            description: text,
            createdAt: DateTime.now(),
            placeId: place?.id,
            placeName: place?.fullName,
            position: place?.position,
            hashtags: _hashtags.toList(),
          ));
      navigator.pop();
    } on JsonBinException catch (error) {
      _show(error.message);
    }
    if (mounted) setState(() => _isPublishing = false);
  }

  @override
  Widget build(BuildContext context) {
    final places = context.watch<FeedProvider>().places;
    final placePhoto = _place?.imageRef;
    final images = [?placePhoto, ...HubImage.cards.keys];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuovo post'),
        actions: [
          TextButton(
            onPressed: _isPublishing ? null : _publish,
            child: Text(_isPublishing ? 'Invio…' : 'Pubblica'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(aspectRatio: 1.4, child: HubImage(_imageRef)),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final ref in images)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true,
                      selected: ref == _imageRef,
                      label: ref == placePhoto ? 'Foto del luogo' : 'Cartolina',
                      child: GestureDetector(
                        onTap: () => setState(() => _imageRef = ref),
                        child: Container(
                          width: 64,
                          clipBehavior: Clip.antiAlias,
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              width: 3,
                              color: ref == _imageRef
                                  ? AppColors.citrus
                                  : Colors.transparent,
                            ),
                          ),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12)),
                          child: HubImage(ref),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: 'Oppure indirizzo https di una tua foto',
              suffixIcon: IconButton(
                tooltip: 'Usa questa foto',
                onPressed: _useUrl,
                icon: const Icon(Icons.check),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Autocomplete<Place>(
            displayStringForOption: (place) => place.fullName,
            optionsBuilder: (value) =>
                places.where((place) => place.matches(value.text)).take(6),
            onSelected: _selectPlace,
            fieldViewBuilder: (_, controller, focusNode, _) => TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: (text) {
                // Testo modificato dopo la scelta: il luogo non vale più.
                if (_place != null && text != _place?.fullName) {
                  setState(() => _place = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Dove sei?',
                hintText: 'Es. Cairoli',
                prefixIcon: const Icon(Icons.place_outlined),
                suffixIcon: _place == null
                    ? null
                    : const Icon(Icons.check_circle, color: AppColors.sea),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _description,
            maxLength: 600,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Descrizione',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.citrus,
              foregroundColor: AppColors.ink,
            ),
            onPressed: _isSuggesting ? null : _suggest,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_isSuggesting
                ? 'Sto pensando…'
                : 'Suggerisci Hashtag con AI'),
          ),
          if (_suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _suggestedByAi
                  ? 'Suggeriti dall’AI: tocca per aggiungerli'
                  : 'AI non disponibile: suggerimenti automatici',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in {..._suggestions, ..._hashtags})
                FilterChip(
                  label: Text('#$tag'),
                  selected: _hashtags.contains(tag),
                  onSelected: (selected) => setState(() =>
                      selected ? _hashtags.add(tag) : _hashtags.remove(tag)),
                ),
            ],
          ),
          TextField(
            controller: _tag,
            decoration: InputDecoration(
              labelText: 'Aggiungi un hashtag',
              suffixIcon: IconButton(
                tooltip: 'Aggiungi hashtag',
                onPressed: _addTag,
                icon: const Icon(Icons.add),
              ),
            ),
            onSubmitted: (_) => _addTag(),
          ),
        ],
      ),
    );
  }
}
