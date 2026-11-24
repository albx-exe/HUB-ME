import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/utils/json_utils.dart';
import '../models/event.dart';
import '../models/place.dart';
import '../models/post.dart';

/// Luoghi ed eventi iniziali, inclusi nell'app: funzionano anche senza rete.
class SeedDataService {
  SeedDataService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<JsonMap> _load(String file) async =>
      jsonDecode(await _bundle.loadString('assets/data/$file')) as JsonMap;

  Future<List<Place>> loadPlaces() async =>
      readList(await _load('places.json'), 'places', Place.fromJson);

  Future<List<Post>> loadPosts() async =>
      readList(await _load('posts.json'), 'posts', Post.fromJson);

  Future<List<Event>> loadEvents() async =>
      readList(await _load('events.json'), 'events', Event.fromJson);
}
