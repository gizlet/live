import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'channel.dart';
import 'presets.dart';
import 'storage/storage.dart';

class ChannelLibrary extends ChangeNotifier {
  ChannelLibrary(this._storage, {this.presets = presetChannels});

  static const _key = 'library';

  final KeyValueStorage _storage;
  final List<Channel> presets;
  final List<Channel> _custom = [];
  String? lastPlayedId;

  String? get importPath => _storage.importPath;

  List<Channel> channels(ChannelKind kind) => [
    ..._custom.where((channel) => channel.kind == kind),
    ...presets.where((channel) => channel.kind == kind),
  ];

  Channel? byId(String? id) {
    if (id == null) return null;
    for (final channel in [..._custom, ...presets]) {
      if (channel.id == id) return channel;
    }
    return null;
  }

  Future<void> load() async {
    final raw = await _storage.read(_key);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _custom
        ..clear()
        ..addAll(
          (json['channels'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(Channel.fromJson)
              .where((channel) => isStreamUrl(channel.url)),
        );
      lastPlayedId = json['lastPlayed'] as String?;
    } on FormatException {
      return;
    } on TypeError {
      return;
    }
    notifyListeners();
  }

  Future<void> add(Channel channel) async {
    _custom.insert(0, channel);
    notifyListeners();
    await _save();
  }

  Future<void> remove(Channel channel) async {
    _custom.removeWhere((item) => item.id == channel.id);
    if (lastPlayedId == channel.id) lastPlayedId = null;
    notifyListeners();
    await _save();
  }

  Future<void> markPlayed(Channel channel) async {
    if (lastPlayedId == channel.id) return;
    lastPlayedId = channel.id;
    await _save();
  }

  /// Imports `channels.m3u` from the save directory. Returns the number added.
  Future<int?> importPlaylist() async {
    final source = await _storage.readImport();
    if (source == null) return null;
    final known = {
      for (final channel in [..._custom, ...presets]) channel.url,
    };
    final fresh = parseM3u(source)
        .where((channel) => known.add(channel.url))
        .toList();
    if (fresh.isEmpty) return 0;
    _custom.insertAll(0, fresh);
    notifyListeners();
    await _save();
    return fresh.length;
  }

  Future<void> _save() => _storage.write(
    _key,
    jsonEncode({
      'version': 1,
      'lastPlayed': lastPlayedId,
      'channels': [for (final channel in _custom) channel.toJson()],
    }),
  );
}
