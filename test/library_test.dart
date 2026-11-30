import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/presets.dart';

import 'memory_storage.dart';

void main() {
  test('presets are valid and unique', () {
    final ids = <String>{};
    final urls = <String>{};
    for (final channel in presetChannels) {
      expect(isStreamUrl(channel.url), isTrue, reason: channel.name);
      expect(ids.add(channel.id), isTrue, reason: channel.id);
      expect(urls.add(channel.url), isTrue, reason: channel.url);
    }
    expect(presetChannels.where((c) => c.kind == ChannelKind.tv), isNotEmpty);
    expect(
      presetChannels.where((c) => c.kind == ChannelKind.radio),
      isNotEmpty,
    );
  });

  test('parses M3U playlists', () {
    final channels = parseM3u('''
#EXTM3U
#EXTINF:-1 tvg-id="a" group-title="News",Channel A
https://example.com/a.m3u8
#EXTINF:-1 group-title="Radio",Station B
http://example.com/b.mp3
#EXTINF:-1,Broken
not a url
https://example.com/c.m3u8
''');
    expect(channels.map((c) => c.name), [
      'Channel A',
      'Station B',
      'example.com',
    ]);
    expect(channels.map((c) => c.kind), [
      ChannelKind.tv,
      ChannelKind.radio,
      ChannelKind.tv,
    ]);
    expect(channels.map((c) => c.id).toSet(), hasLength(3));
  });

  test('stores custom channels and the last played channel', () async {
    final storage = MemoryStorage();
    final library = ChannelLibrary(storage);
    final custom = Channel.custom(
      name: 'Mine',
      url: 'https://example.com/live.m3u8',
      kind: ChannelKind.radio,
    );
    await library.add(custom);
    await library.markPlayed(custom);

    final reloaded = ChannelLibrary(storage);
    await reloaded.load();
    expect(reloaded.channels(ChannelKind.radio).first.name, 'Mine');
    expect(reloaded.channels(ChannelKind.radio).first.custom, isTrue);
    expect(reloaded.lastPlayedId, custom.id);

    await reloaded.remove(reloaded.channels(ChannelKind.radio).first);
    final empty = ChannelLibrary(storage);
    await empty.load();
    expect(empty.channels(ChannelKind.radio).where((c) => c.custom), isEmpty);
    expect(empty.lastPlayedId, isNull);
  });

  test('imports only new playlist entries', () async {
    final storage = MemoryStorage()
      ..playlist =
          '#EXTM3U\n#EXTINF:-1,New\nhttps://example.com/new.m3u8\n'
          '#EXTINF:-1,Dup\n${presetChannels.first.url}\n';
    final library = ChannelLibrary(storage);
    expect(await library.importPlaylist(), 1);
    expect(await library.importPlaylist(), 0);
    expect(await ChannelLibrary(MemoryStorage()).importPlaylist(), isNull);
  });

  test('ignores corrupt saves', () async {
    final storage = MemoryStorage()..values['library'] = '{not json';
    final library = ChannelLibrary(storage);
    await library.load();
    expect(library.channels(ChannelKind.tv), isNotEmpty);
  });
}
