import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/presets.dart';
import 'package:gizlet_live/src/storage/storage.dart';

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

  test('parses M3U playlists with radio hints, audio URLs, and fallback', () {
    final channels = parseM3u('''
#EXTM3U
#EXTINF:-1 tvg-id="a" group-title="News",Channel A
https://example.com/a.m3u8
#EXTINF:-1 group-title="Radio",Station B
http://example.com/b.mp3
#EXTINF:-1 group-title="音乐广播",CNR Music
https://example.com/cnr.m3u8
#EXTINF:-1 group-title="中央广播电视总台",CCTV-1
https://example.com/cctv.m3u8
#EXTINF:-1 group-title="News, Radio",Talk, FM
https://example.com/talk.m3u8
#EXTINF:-1 group-title='News, Radio',Single Quote FM
https://example.com/single-quote.m3u8
#EXTINF:-1,Bare AAC
http://example.com/live.aac?token=1
#EXTINF:-1,EXTGRP Radio
#EXTGRP:央广电台
https://example.com/extgrp.m3u8
#EXTINF:-1,Broken
not a url
https://example.com/c.m3u8
''');
    expect(channels.map((c) => c.name), [
      'Channel A',
      'Station B',
      'CNR Music',
      'CCTV-1',
      'Talk, FM',
      'Single Quote FM',
      'Bare AAC',
      'EXTGRP Radio',
      'example.com',
    ]);
    expect(channels.map((c) => c.kind), [
      ChannelKind.tv,
      ChannelKind.radio,
      ChannelKind.radio,
      ChannelKind.tv,
      ChannelKind.radio,
      ChannelKind.radio,
      ChannelKind.radio,
      ChannelKind.radio,
      ChannelKind.tv,
    ]);
    expect(channels.map((c) => c.id).toSet(), hasLength(9));

    final radioFallback = parseM3u('''
#EXTM3U
#EXTINF:-1 ,BCC中广流行
http://stream.rcs.revma.com/aw9uqyxy2tzuv
#EXTINF:-1 ,China Plus Radio
https://sk.cri.cn/am846.m3u8
#EXTINF:-1 radio="false",Explicit TV
https://example.com/explicit-tv.m3u8
''', fallback: ChannelKind.radio);
    expect(radioFallback.map((c) => c.kind), [
      ChannelKind.radio,
      ChannelKind.radio,
      ChannelKind.tv,
    ]);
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

  test(
    'imports new playlist entries and reclassifies existing custom ones',
    () async {
      final storage = MemoryStorage()
        ..playlist =
            '#EXTM3U\n#EXTINF:-1,New\nhttps://example.com/new.m3u8\n'
            '#EXTINF:-1,Dup\n${presetChannels.first.url}\n';
      final library = ChannelLibrary(storage);

      final first = await library.importPlaylist();
      expect(first, isNotNull);
      expect(first!.addedTv, 1);
      expect(first.addedRadio, 0);
      expect(first.moved, 0);
      final originalId = library.channels(ChannelKind.tv).first.id;

      final repeat = await library.importPlaylist();
      expect(repeat!.isEmpty, isTrue);

      // Re-importing the same playlist as radio moves custom channels to radio.
      final moved = await library.importPlaylist(fallback: ChannelKind.radio);
      expect(moved!.added, 0);
      expect(moved.movedToRadio, 1);
      expect(
        library
            .channels(ChannelKind.tv)
            .where((c) => c.url == 'https://example.com/new.m3u8'),
        isEmpty,
      );
      final movedChannel = library.channels(ChannelKind.radio).first;
      expect(movedChannel.url, 'https://example.com/new.m3u8');
      expect(movedChannel.id, originalId);

      // Presets are untouched and missing playlists return null.
      expect(
        library
            .channels(ChannelKind.tv)
            .any((c) => c.url == presetChannels.first.url),
        isTrue,
      );
      expect(await ChannelLibrary(MemoryStorage()).importPlaylist(), isNull);
    },
  );

  test('ignores corrupt saves', () async {
    final storage = MemoryStorage()..values['library'] = '{not json';
    final library = ChannelLibrary(storage);
    await library.load();
    expect(library.channels(ChannelKind.tv), isNotEmpty);
  });

  test(
    'addStream validates, deduplicates, and auto-classifies audio',
    () async {
      final storage = MemoryStorage();
      final library = ChannelLibrary(storage);
      addTearDown(library.dispose);

      final invalid = await library.addStream(url: 'not-a-url');
      expect(invalid.status, AddChannelStatus.invalidUrl);

      final presetDup = await library.addStream(url: presetChannels.first.url);
      expect(presetDup.status, AddChannelStatus.duplicate);

      final audio = await library.addStream(
        url: 'https://radio.example.com/live.aac',
      );
      expect(audio.ok, isTrue);
      expect(audio.channel!.kind, ChannelKind.radio);
      expect(audio.channel!.name, 'radio.example.com');

      final customDup = await library.addStream(
        url: 'https://radio.example.com/live.aac',
      );
      expect(customDup.status, AddChannelStatus.duplicate);

      final tv = await library.addStream(
        url: 'https://tv.example.com/stream.m3u8',
        name: 'My TV',
      );
      expect(tv.ok, isTrue);
      expect(tv.channel!.kind, ChannelKind.tv);
      expect(tv.channel!.id, isNot(audio.channel!.id));
    },
  );

  test('importM3u strips UTF-8 BOM and serializes concurrent saves', () async {
    final storage = _SerialCheckStorage();
    final library = ChannelLibrary(storage);
    addTearDown(library.dispose);

    final summary = await library.importM3u(
      '\uFEFF#EXTINF:-1,BOM Channel\nhttps://example.com/bom.m3u8\n',
    );
    expect(summary.addedTv, 1);
    expect(library.channels(ChannelKind.tv).first.name, 'BOM Channel');

    await Future.wait([
      library.addStream(url: 'https://example.com/a.m3u8', name: 'A'),
      library.addStream(url: 'https://example.com/b.m3u8', name: 'B'),
      library.addStream(url: 'https://example.com/c.m3u8', name: 'C'),
    ]);
    expect(storage.overlappingWrites, 0);
    expect(storage.lastWritten, contains('https://example.com/c.m3u8'));
  });
}

class _SerialCheckStorage implements KeyValueStorage {
  int _inFlight = 0;
  int overlappingWrites = 0;
  String? lastWritten;

  @override
  String? get importPath => null;

  @override
  Future<String?> read(String key) async => lastWritten;

  @override
  Future<String?> readImport() async => null;

  @override
  Future<void> write(String key, String value) async {
    _inFlight++;
    if (_inFlight > 1) overlappingWrites++;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      lastWritten = value;
    } finally {
      _inFlight--;
    }
  }
}
