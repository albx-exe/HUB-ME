import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../models/place.dart';
import '../../models/post.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/groq_service.dart';
import '../../services/jsonbin_service.dart';
import '../../services/media_service.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_image.dart';
import 'location_picker_screen.dart';

/// Creazione di un post: foto o video (facoltativi), posizione, testo e
/// hashtag AI. Si può pubblicare subito o salvare come bozza; con [draft]
/// si riprende una bozza salvata.
class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key, this.draft, this.asLocalFavorite = false});

  /// Bozza da modificare; null per un post nuovo.
  final Post? draft;

  /// Apre il form già nella categoria "Preferiti dei Messinesi".
  final bool asLocalFavorite;

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _description = TextEditingController();
  final _url = TextEditingController();
  final _tag = TextEditingController();
  final _placeField = TextEditingController();
  final _placeFocus = FocusNode();

  /// Luogo del catalogo, oppure punto scelto sulla mappa.
  Place? _place;
  PickedLocation? _picked;

  /// Foto e video scelti dal telefono (vero = video), caricati solo al
  /// momento di postare.
  final List<(XFile, bool)> _files = [];
  String _imageRef = HubImage.cards.keys.first;

  bool _isPrivate = false;

  /// Categoria "Preferiti dei Messinesi".
  late bool _localFavorite = widget.asLocalFavorite;

  /// Foto e video già caricati nella bozza, oltre al primo.
  List<PostMedia> _keptExtra = const [];
  bool _isSavingDraft = false;

  /// Valore di [_imageRef] per un post senza foto.
  static const _noPhoto = '';

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    if (draft == null) return;
    _description.text = draft.description;
    _imageRef = draft.imageRef;
    _keptExtra = draft.extraMedia;
    _isPrivate = draft.isPrivate;
    _localFavorite = draft.localFavorite || widget.asLocalFavorite;
    _hashtags.addAll(draft.hashtags);
    final placeId = draft.placeId;
    final place = placeId == null
        ? null
        : context.read<CatalogProvider>().placeById(placeId);
    final position = draft.position;
    if (place != null) {
      _place = place;
    } else if (position != null) {
      _picked = PickedLocation(
        position: position,
        name: draft.placeName ?? 'Punto sulla mappa',
      );
    }
    _placeField.text = _placeName ?? '';
  }

  List<String> _suggestions = [];
  final Set<String> _hashtags = {};
  bool _suggestedByAi = false;
  bool _isSuggesting = false;
  bool _isPublishing = false;

  String? get _placeName => _place?.fullName ?? _picked?.name;
  LatLng? get _position => _place?.position ?? _picked?.position;

  @override
  void dispose() {
    _description.dispose();
    _url.dispose();
    _tag.dispose();
    _placeField.dispose();
    _placeFocus.dispose();
    super.dispose();
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _selectPlace(Place place) => setState(() {
    final oldPhoto = _place?.imageRef;
    _place = place;
    _picked = null;
    // Si propone la foto del luogo, se non ne è già stata scelta un'altra.
    if (_files.isEmpty &&
        (_imageRef.startsWith('card:') || _imageRef == oldPhoto)) {
      _imageRef = place.imageRef ?? HubImage.cards.keys.first;
    }
  });

  Future<void> _pickOnMap() async {
    final picked = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          places: context.read<CatalogProvider>().places,
          initial: _position,
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      final known = picked.place;
      if (known != null) {
        _selectPlace(known);
      } else {
        _place = null;
        _picked = picked;
      }
      _placeField.text = _placeName ?? '';
    });
  }

  Future<void> _pickMedia({required bool video, required bool camera}) async {
    final media = context.read<MediaService>();
    try {
      final picked = camera
          ? [
              ?(video
                  ? await media.pickVideo(fromCamera: true)
                  : await media.pickImage(fromCamera: true)),
            ]
          : await media.pickMany();
      final room = Post.maxMedia - _files.length;
      if (picked.length > room) {
        _show('Al massimo ${Post.maxMedia} foto e video per post.');
      }
      setState(
        () => _files.addAll(
          picked
              .take(room)
              .map((file) => (file, MediaService.isVideoFile(file))),
        ),
      );
    } catch (_) {
      _show('Impossibile aprire la galleria o la fotocamera.');
    }
  }

  Future<void> _suggest() async {
    final text = _description.text.trim();
    if (text.isEmpty && _placeName == null) {
      _show('Scrivi una descrizione o scegli un luogo.');
      return;
    }
    setState(() => _isSuggesting = true);
    final result = await context.read<GroqService>().suggestHashtags(
      description: text,
      placeName: _placeName,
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
    setState(() {
      _files.clear();
      _imageRef = uri.toString();
    });
  }

  /// Pubblica, oppure con [asDraft] salva come bozza.
  Future<void> _save({required bool asDraft}) async {
    final user = context.read<SessionProvider>().user;
    final text = _description.text.trim();
    if (user == null) return;
    if (text.isEmpty && !asDraft) {
      _show('Scrivi una descrizione.');
      return;
    }
    if (_localFavorite && _place == null && !asDraft) {
      _show(
        'Per i Preferiti dei Messinesi scegli un posto dall’elenco in '
        '“Dove sei?”.',
      );
      return;
    }
    final feed = context.read<FeedProvider>();
    final media = context.read<MediaService>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final place = _place;
    setState(() => asDraft ? _isSavingDraft = true : _isPublishing = true);
    try {
      final uploaded = <PostMedia>[
        for (final (file, isVideo) in _files)
          PostMedia(
            await media.store(file, isVideo: isVideo, isDemo: user.isDemo),
            isVideo ? MediaType.video : MediaType.image,
          ),
      ];
      final first = uploaded.firstOrNull;
      final ref = first?.ref ?? _imageRef;
      // Foto della bozza ancora valide se non ne sono state scelte di nuove.
      final keepDraftMedia =
          first == null && _imageRef == widget.draft?.imageRef;
      await feed.publish(
        Post(
          id: widget.draft?.id ?? const Uuid().v4(),
          authorId: user.id,
          authorName: user.displayName,
          authorPhotoUrl: user.photoUrl,
          imageRef: ref,
          mediaType: first?.type ?? MediaType.image,
          extraMedia: keepDraftMedia ? _keptExtra : uploaded.skip(1).toList(),
          imageCredit: first == null && place != null && ref == place.imageRef
              ? place.imageCredit
              : null,
          description: text,
          createdAt: DateTime.now(),
          placeId: place?.id,
          placeName: _placeName,
          position: _position,
          hashtags: _hashtags.toList(),
          isPrivate: _isPrivate,
          authorType: user.userType,
          isDraft: asDraft,
          localFavorite: _localFavorite && place != null,
        ),
      );
      if (asDraft) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Bozza salvata: la trovi nel profilo, in “Le mie bozze”.',
            ),
          ),
        );
      }
      navigator.pop();
    } on MediaException catch (error) {
      _show(error.message);
    } on JsonBinException catch (error) {
      _show(error.message);
    }
    if (mounted) {
      setState(() {
        _isPublishing = false;
        _isSavingDraft = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = context.watch<CatalogProvider>().places;
    final isLocal = context.select<SessionProvider, bool>(
      (s) => s.user?.isLocal ?? false,
    );
    final placePhoto = _place?.imageRef;
    final firstFile = _files.firstOrNull;
    final noPhoto = firstFile == null && _imageRef == _noPhoto;
    final busy = _isPublishing || _isSavingDraft;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.draft == null ? 'Nuovo post' : 'Modifica bozza'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_localFavorite)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: HubPill(
                  label: 'Categoria: Preferiti dei Messinesi',
                  icon: Icons.favorite,
                ),
              ),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: noPhoto
                  ? Container(
                      height: 72,
                      color: context.card,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notes, color: context.muted),
                          const SizedBox(width: 8),
                          Text(
                            'Post senza foto: solo testo',
                            style: TextStyle(color: context.muted),
                          ),
                        ],
                      ),
                    )
                  : AspectRatio(
                      aspectRatio: 1.25,
                      child: firstFile == null
                          ? HubImage(_imageRef)
                          : firstFile.$2
                          ? const ColoredBox(
                              color: Color(0xFF0B1220),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.videocam,
                                      size: 48,
                                      color: Colors.white,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'Video pronto',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Image.file(
                              File(firstFile.$1.path),
                              fit: BoxFit.cover,
                            ),
                    ),
            ),
          ),
          if (_files.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final (index, (file, isVideo)) in _files.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox.square(
                              dimension: 64,
                              child: isVideo
                                  ? const ColoredBox(
                                      color: Color(0xFF0B1220),
                                      child: Icon(
                                        Icons.videocam,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Image.file(
                                      File(file.path),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: IconButton(
                              tooltip: 'Togli',
                              iconSize: 16,
                              onPressed: () =>
                                  setState(() => _files.removeAt(index)),
                              icon: const Icon(
                                Icons.cancel,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '${_files.length}/${Post.maxMedia} foto e video',
            style: TextStyle(color: context.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Galleria (più file)'),
                onPressed: () => _pickMedia(video: false, camera: false),
              ),
              ActionChip(
                avatar: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Scatta'),
                onPressed: () => _pickMedia(video: false, camera: true),
              ),
              ActionChip(
                avatar: const Icon(Icons.videocam_outlined, size: 18),
                label: const Text('Registra'),
                onPressed: () => _pickMedia(video: true, camera: true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true,
                    selected: noPhoto,
                    label: 'Nessuna foto',
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _files.clear();
                        _imageRef = _noPhoto;
                      }),
                      child: Container(
                        width: 60,
                        decoration: BoxDecoration(
                          color: context.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            width: noPhoto ? 3 : 1,
                            color: noPhoto ? AppColors.violet : context.outline,
                          ),
                        ),
                        child: Icon(
                          Icons.hide_image_outlined,
                          color: context.muted,
                        ),
                      ),
                    ),
                  ),
                ),
                for (final ref in [?placePhoto, ...HubImage.cards.keys])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true,
                      selected: _files.isEmpty && ref == _imageRef,
                      label: ref == placePhoto ? 'Foto del luogo' : 'Cartolina',
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _files.clear();
                          _imageRef = ref;
                        }),
                        child: Container(
                          width: 60,
                          clipBehavior: Clip.antiAlias,
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              width: 3,
                              color: _files.isEmpty && ref == _imageRef
                                  ? AppColors.violet
                                  : Colors.transparent,
                            ),
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: HubImage(ref),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: 'Oppure link https di una foto',
              suffixIcon: IconButton(
                tooltip: 'Usa questa foto',
                onPressed: _useUrl,
                icon: const Icon(Icons.check),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Autocomplete<Place>(
            textEditingController: _placeField,
            focusNode: _placeFocus,
            displayStringForOption: (place) => place.fullName,
            optionsBuilder: (value) =>
                places.where((place) => place.matches(value.text)).take(6),
            onSelected: _selectPlace,
            fieldViewBuilder: (_, controller, focusNode, _) => TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: (text) {
                // Testo cambiato dopo la scelta: il luogo non vale più.
                if (text != _placeName) {
                  setState(() {
                    _place = null;
                    _picked = null;
                  });
                }
              },
              decoration: InputDecoration(
                labelText: 'Dove sei?',
                hintText: 'Es. Cairoli',
                prefixIcon: const Icon(Icons.place_outlined),
                suffixIcon: _position == null
                    ? null
                    : const Icon(Icons.check_circle, color: AppColors.sea),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _pickOnMap,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Scegli il punto sulla mappa'),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _description,
            maxLength: 600,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Descrizione',
              alignLabelWithHint: true,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _isSuggesting ? null : _suggest,
            icon: const Icon(Icons.auto_awesome, color: AppColors.violet),
            label: Text(
              _isSuggesting ? 'Sto pensando…' : 'Suggerisci Hashtag con AI',
            ),
          ),
          if (_suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _suggestedByAi
                  ? 'Suggeriti dall’AI: tocca per aggiungerli'
                  : 'AI non disponibile: suggerimenti automatici',
              style: TextStyle(color: context.muted),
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
                  onSelected: (selected) => setState(
                    () => selected ? _hashtags.add(tag) : _hashtags.remove(tag),
                  ),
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
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(_isPrivate ? Icons.handshake : Icons.public),
            title: const Text('Visibile solo agli amici'),
            subtitle: const Text(
              'Lo vedono solo le persone che segui e che ti seguono',
            ),
            value: _isPrivate,
            onChanged: (value) => setState(() => _isPrivate = value),
          ),
          if (isLocal || _localFavorite)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.favorite_outline),
              title: const Text('Preferiti dei Messinesi'),
              subtitle: const Text(
                'Consiglia questo posto: conta di più nella sezione della Home',
              ),
              value: _localFavorite,
              onChanged: (value) => setState(() => _localFavorite = value),
            ),
          const SizedBox(height: 12),
          _PostMeButton(
            isBusy: _isPublishing,
            onPressed: busy ? null : () => _save(asDraft: false),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : () => _save(asDraft: true),
            icon: const Icon(Icons.save_outlined),
            label: Text(_isSavingDraft ? 'Salvataggio…' : 'Salva come bozza'),
          ),
        ],
      ),
    );
  }
}

/// Pulsante finale con il nome del progetto.
class _PostMeButton extends StatelessWidget {
  const _PostMeButton({required this.isBusy, required this.onPressed});

  final bool isBusy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: AppColors.seaGradient,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: AppColors.sea.withValues(alpha: 0.35),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onPressed,
        child: SizedBox(
          height: 58,
          child: Center(
            child: Text(
              isBusy ? 'Invio…' : 'Post ME',
              style: const TextStyle(
                fontFamily: 'Sora',
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
