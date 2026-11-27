import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/session_provider.dart';
import '../../services/media_service.dart';
import '../feed/post_card.dart';

/// Modifica di foto, nome e presentazione.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final UserAccount _user = context.read<SessionProvider>().user!;
  late final _name = TextEditingController(text: _user.displayName);
  late final _bio = TextEditingController(text: _user.bio);
  XFile? _photo;
  bool _isSaving = false;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick(bool camera) async {
    try {
      final file = await context.read<MediaService>().pickImage(
        fromCamera: camera,
      );
      if (file != null) setState(() => _photo = file);
    } catch (_) {
      _show('Impossibile aprire la galleria o la fotocamera.');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _show('Il nome non può essere vuoto.');
      return;
    }
    final session = context.read<SessionProvider>();
    final media = context.read<MediaService>();
    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      final photo = _photo;
      final url = photo == null
          ? null
          : await media.store(photo, isVideo: false, isDemo: _user.isDemo);
      final synced = await session.updateProfile(
        displayName: name,
        bio: _bio.text.trim(),
        photoUrl: url,
      );
      if (!synced) {
        _show('Salvato sul telefono: lo invieremo appena possibile.');
      }
      navigator.pop();
    } on MediaException catch (error) {
      _show(error.message);
    }
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return Scaffold(
      appBar: AppBar(title: const Text('Modifica profilo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: photo == null
                ? UserAvatar(
                    name: _user.displayName,
                    photo: _user.photoUrl,
                    radius: 56,
                  )
                : CircleAvatar(
                    radius: 56,
                    backgroundImage: FileImage(File(photo.path)),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _pick(false),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galleria'),
              ),
              TextButton.icon(
                onPressed: () => _pick(true),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Scatta'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            maxLength: UserAccount.maxNameLength,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _bio,
            maxLength: UserAccount.maxBioLength,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Bio',
              hintText: 'Es. Studentessa a Messina, amo il mare e la granita',
              alignLabelWithHint: true,
            ),
          ),
          Text(
            'Nome, foto e bio sono visibili agli altri utenti. I post già '
            'pubblicati mantengono il nome di allora.',
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? 'Salvataggio…' : 'Salva'),
          ),
        ],
      ),
    );
  }
}
