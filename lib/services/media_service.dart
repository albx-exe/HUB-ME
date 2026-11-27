import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/config/api_config.dart';

class MediaException implements Exception {
  const MediaException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Foto e video scelti dalla galleria, dai file o scattati con la fotocamera.
///
/// - Modalità ufficiale: il file va su Cloudinary e nel post si salva l'URL.
/// - Modalità Demo: il file resta sul telefono, come il resto dei dati Demo.
class MediaService {
  MediaService({http.Client? client, ImagePicker? picker})
    : _client = client ?? http.Client(),
      _picker = picker ?? ImagePicker();

  static const maxVideoBytes = 50 * 1024 * 1024;
  static const maxVideoLength = Duration(seconds: 60);

  final http.Client _client;
  final ImagePicker _picker;

  /// Foto ridimensionata: pesa meno da caricare e da scaricare.
  Future<XFile?> pickImage({required bool fromCamera}) => _picker.pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 82,
  );

  Future<XFile?> pickVideo({required bool fromCamera}) => _picker.pickVideo(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    maxDuration: maxVideoLength,
  );

  /// Più foto e video insieme dalla galleria.
  Future<List<XFile>> pickMany() => _picker.pickMultipleMedia(
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 82,
  );

  static bool isVideoFile(XFile file) {
    final name = file.name.toLowerCase();
    return (file.mimeType?.startsWith('video/') ?? false) ||
        ['.mp4', '.mov', '.3gp', '.webm', '.mkv'].any(name.endsWith);
  }

  /// Restituisce l'indirizzo da salvare nel post o nel profilo.
  Future<String> store(
    XFile file, {
    required bool isVideo,
    required bool isDemo,
  }) async {
    if (isVideo && await file.length() > maxVideoBytes) {
      throw const MediaException('Video troppo grande: massimo 50 MB.');
    }
    return isDemo ? _keepOnDevice(file) : _upload(file, isVideo: isVideo);
  }

  Future<String> _keepOnDevice(XFile file) async {
    final folder = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/media',
    );
    await folder.create(recursive: true);
    final extension = file.name.contains('.')
        ? file.name.split('.').last
        : 'jpg';
    final path = '${folder.path}/${const Uuid().v4()}.$extension';
    await file.saveTo(path);
    return path;
  }

  Future<String> _upload(XFile file, {required bool isVideo}) async {
    if (!ApiConfig.isCloudinaryConfigured) {
      throw const MediaException(
        'Caricamento non configurato: usa una foto del luogo o un link.',
      );
    }
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse(
              'https://api.cloudinary.com/v1_1/'
              '${ApiConfig.cloudinaryCloudName}/${isVideo ? 'video' : 'image'}/upload',
            ),
          )
          ..fields['upload_preset'] = ApiConfig.cloudinaryUploadPreset
          ..files.add(await http.MultipartFile.fromPath('file', file.path));
    try {
      final response = await http.Response.fromStream(
        await _client
            .send(request)
            .timeout(Duration(seconds: isVideo ? 180 : 60)),
      );
      final body = jsonDecode(response.body);
      final url = body is Map ? body['secure_url'] : null;
      if (response.statusCode == 200 && url is String) return url;
      throw MediaException('Caricamento rifiutato (${response.statusCode}).');
    } on TimeoutException {
      throw const MediaException('Caricamento troppo lento: riprova.');
    } on MediaException {
      rethrow;
    } catch (_) {
      throw const MediaException(
        'Caricamento non riuscito: controlla la rete.',
      );
    }
  }

  /// Anteprima di un video Cloudinary: lo stesso file in formato immagine.
  static String? videoThumbnail(String url) =>
      url.contains('res.cloudinary.com') && url.contains('/video/upload/')
      ? '${url.substring(0, url.lastIndexOf('.'))}.jpg'
      : null;
}
