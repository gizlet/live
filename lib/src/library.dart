import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'channel.dart';
import 'presets.dart';
import 'storage/storage.dart';

class ImportSummary {
  const ImportSummary({
    this.addedTv = 0,
    this.addedRadio = 0,
    this.movedToTv = 0,
    this.movedToRadio = 0,
  });

  final int addedTv;
  final int addedRadio;
  final int movedToTv;
  final int movedToRadio;

  int get added => addedTv + addedRadio;
  int get moved => movedToTv + movedToRadio;
  int get total => added + moved;
  bool get isEmpty => total == 0;
}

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

  /// Imports `channels.m3u` from the save directory. Entries without an
  /// explicit TV/radio hint use [fallback]. Existing custom channels whose
  /// kind changes are moved to the new section. Returns `null` when the file
  /// is missing.
  Future<ImportSummary?> importPlaylist({
    ChannelKind fallback = ChannelKind.tv,
  }) async {
    final source = await _storage.readImport();
    if (source == null) return null;
    final presetUrls = {for (final channel in presets) channel.url};
    final customIndices = <String, List<int>>{};
    for (var i = 0; i < _custom.length; i++) {
      customIndices.putIfAbsent(_custom[i].url, () => []).add(i);
    }
    final seen = <String>{};
    final fresh = <Channel>[];
    var addedTv = 0;
    var addedRadio = 0;
    var movedToTv = 0;
    var movedToRadio = 0;

    for (final channel in parseM3u(source, fallback: fallback)) {
      if (!seen.add(channel.url)) continue;
      if (presetUrls.contains(channel.url)) continue;
      final existingIndices = customIndices[channel.url];
      if (existingIndices != null) {
        for (final idx in existingIndices) {
          final existing = _custom[idx];
          if (existing.kind == channel.kind) continue;
          _custom[idx] = existing.withKind(channel.kind);
          if (channel.kind == ChannelKind.radio) {
            movedToRadio++;
          } else {
            movedToTv++;
          }
        }
        continue;
      }
      fresh.add(channel);
      if (channel.kind == ChannelKind.radio) {
        addedRadio++;
      } else {
        addedTv++;
      }
    }

    final summary = ImportSummary(
      addedTv: addedTv,
      addedRadio: addedRadio,
      movedToTv: movedToTv,
      movedToRadio: movedToRadio,
    );
    if (summary.isEmpty) return summary;
    if (fresh.isNotEmpty) {
      _custom.insertAll(0, fresh);
    }
    notifyListeners();
    await _save();
    return summary;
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
