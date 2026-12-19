import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_gizlet/media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/art/art.dart';
import 'package:gizlet_live/src/art/art_io.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/media_session.dart';
import 'package:gizlet_live/src/player.dart';

import 'memory_storage.dart';

const methods = MethodChannel('gizlet/media');

const channels = [
  Channel(
    id: 'a',
    name: '城市夜跑电台',
    tagline: 'Lofi · 24 小时',
    url: 'https://example.com/a.mp3',
    kind: ChannelKind.radio,
  ),
  Channel(
    id: 'b',
    name: '海边慢摇',
    tagline: 'Chill · 厦门',
    url: 'https://example.com/b.mp3',
    kind: ChannelKind.radio,
  ),
  Channel(
    id: 'c',
    name: '深夜新闻',
    url: 'https://news.example.com/c.mp3',
    kind: ChannelKind.radio,
  ),
  Channel(
    id: 'tv',
    name: 'TV',
    url: 'https://example.com/tv.m3u8',
    kind: ChannelKind.tv,
  ),
];

/// Plays nothing; just moves through the states LivePlayer goes through.
class FakePlayer extends LivePlayer {
  final played = <String>[];
  int stops = 0;

  @override
  Future<void> play(Channel next) async {
    played.add(next.id);
    channel = next;
    status = PlaybackStatus.connecting;
    notifyListeners();
    await Future<void>.delayed(Duration.zero);
    status = PlaybackStatus.playing;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    stops++;
    channel = null;
    status = PlaybackStatus.idle;
    notifyListeners();
  }

  /// What LivePlayer does on a timeout or stream error: keeps the channel.
  void fail() {
    status = PlaybackStatus.error;
    error = 'timeout';
    notifyListeners();
  }
}

class FakeArt implements ChannelArt {
  @override
  Future<String?> pathFor(Channel channel) async =>
      '/save/cache/art/${channel.id}.png';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late ChannelLibrary library;
  late FakePlayer player;
  late LiveMediaSession media;

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  List<String> methodsCalled() => [for (final call in calls) call.method];

  MethodCall last(String method) =>
      calls.lastWhere((call) => call.method == method);

  setUp(() async {
    calls = [];
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return null;
    });
    library = ChannelLibrary(MemoryStorage(), presets: channels);
    player = FakePlayer();
    media = LiveMediaSession(library: library, player: player, art: FakeArt())
      ..start();
    await settle();
  });

  tearDown(() async {
    await media.dispose();
    messenger.setMockMethodCallHandler(methods, null);
  });

  test('reports nothing until a channel plays', () {
    // getStatus is the runner probe behind the commands stream.
    expect(calls.where((call) => call.method != 'getStatus'), isEmpty);
  });

  test('reports the playing channel, its list and the live state', () async {
    await player.play(channels[1]);
    await settle();

    expect(last('setActions').arguments, {
      'actions': ['play', 'pause', 'next', 'previous', 'skipto', 'stop'],
    });
    expect(last('setInfo').arguments, {
      'title': '海边慢摇',
      'artist': 'Chill · 厦门',
      'album': null,
      'artPath': '/save/cache/art/b.png',
      'duration': 0.0,
    });
    final list = last('setList').arguments as Map;
    expect(list['heading'], anyOf('频道', 'Channels'));
    expect(list['items'], [
      {'title': '城市夜跑电台', 'subtitle': 'Lofi · 24 小时'},
      {'title': '海边慢摇', 'subtitle': 'Chill · 厦门'},
      {'title': '深夜新闻', 'subtitle': 'news.example.com'},
    ]);
    expect(last('setCurrent').arguments, {'index': 1});
    expect(last('setState').arguments, {'state': 'playing', 'position': null});
    // The state line creates the session, so it comes after the rest.
    expect(
      methodsCalled().indexOf('setState'),
      greaterThan(methodsCalled().indexOf('setList')),
    );
    expect(methodsCalled().where((m) => m == 'setState'), hasLength(1));

    await player.stop();
    await settle();
    expect(last('setState').arguments, {'state': 'stopped', 'position': null});
  });

  test('previous, next and skipto switch channels of the same kind', () async {
    await player.play(channels[0]);
    await settle();

    await media.handle(const MediaNext());
    await media.handle(const MediaNext());
    await media.handle(const MediaNext());
    await media.handle(const MediaPrevious());
    await media.handle(const MediaSkipTo(2));
    await media.handle(const MediaSkipTo(7));
    await settle();

    expect(player.played, ['a', 'b', 'c', 'a', 'c', 'c']);
    expect(library.lastPlayedId, 'c');
    expect(last('setCurrent').arguments, {'index': 2});
    expect((last('setInfo').arguments as Map)['title'], '深夜新闻');
  });

  test(
    'pause stops the stream but keeps the channel; play tunes it in',
    () async {
      await player.play(channels[1]);
      await settle();

      await media.handle(const MediaPause());
      await settle();
      expect(player.stops, 1);
      expect(last('setState').arguments, {'state': 'paused', 'position': null});
      // Still the same channel on the Now Playing page.
      expect(last('setCurrent').arguments, {'index': 1});

      // Next while paused moves on from the paused channel.
      await media.handle(const MediaNext());
      await settle();
      expect(player.played.last, 'c');
      expect(last('setState').arguments, {
        'state': 'playing',
        'position': null,
      });

      await media.handle(const MediaPause());
      await media.handle(const MediaPlay());
      await settle();
      expect(player.played.last, 'c');
      expect(last('setState').arguments, {
        'state': 'playing',
        'position': null,
      });

      // Stop forgets the paused channel.
      await media.handle(const MediaPause());
      await media.handle(const MediaStop());
      await settle();
      expect(last('setState').arguments, {
        'state': 'stopped',
        'position': null,
      });
      final played = player.played.length;
      await media.handle(const MediaPlay());
      await settle();
      // Play after stop starts the channel played last.
      expect(player.played, hasLength(played + 1));
      expect(player.played.last, 'c');
    },
  );

  test('play retries a stream that failed', () async {
    await player.play(channels[1]);
    await settle();
    player.fail();
    await settle();
    expect(last('setState').arguments, {'state': 'stopped', 'position': null});

    // Pause has nothing to pause.
    await media.handle(const MediaPause());
    expect(player.stops, 0);

    await media.handle(const MediaPlay());
    await settle();
    expect(player.played, ['b', 'b']);
    expect(last('setState').arguments, {'state': 'playing', 'position': null});
  });

  test('a paused channel deleted from the library is dropped', () async {
    final custom = Channel.custom(
      name: 'My radio',
      url: 'https://example.com/mine.mp3',
      kind: ChannelKind.radio,
    );
    await library.add(custom);
    await player.play(custom);
    await settle();
    await media.handle(const MediaPause());
    await settle();
    expect(last('setState').arguments, {'state': 'paused', 'position': null});

    await library.remove(custom);
    await settle();
    expect(last('setState').arguments, {'state': 'stopped', 'position': null});

    // Play doesn't bring it back, and it isn't remembered as last played.
    await media.handle(const MediaPlay());
    await settle();
    expect(player.played, [custom.id]);
    expect(library.lastPlayedId, isNot(custom.id));
  });

  test(
    'a paused channel reclassified to radio updates its list and kind',
    () async {
      final storage = MemoryStorage()
        ..playlist = '#EXTM3U\n#EXTINF:-1,CNR\nhttps://example.com/cnr.m3u8\n';
      final localLibrary = ChannelLibrary(storage, presets: channels);
      final localPlayer = FakePlayer();
      final localMedia = LiveMediaSession(
        library: localLibrary,
        player: localPlayer,
        art: FakeArt(),
      )..start();
      addTearDown(localMedia.dispose);
      await settle();

      await localLibrary.importPlaylist(fallback: ChannelKind.tv);
      final imported = localLibrary.channels(ChannelKind.tv).first;
      expect(imported.kind, ChannelKind.tv);
      await localPlayer.play(imported);
      await settle();
      await localMedia.handle(const MediaPause());
      await settle();

      await localLibrary.importPlaylist(fallback: ChannelKind.radio);
      await settle();

      final list = last('setList').arguments as Map;
      expect((list['items'] as List).first, {
        'title': 'CNR',
        'subtitle': 'example.com',
      });
      expect(last('setCurrent').arguments, {'index': 0});

      await localMedia.handle(const MediaPlay());
      await settle();
      expect(localPlayer.channel?.kind, ChannelKind.radio);
    },
  );

  test('ending the session on dispose', () async {
    await player.play(channels[0]);
    await settle();
    await media.dispose();
    expect(calls.last.method, 'end');
  });

  test('renders a channel badge to a PNG once', () async {
    final directory = Directory.systemTemp.createTempSync('live-art-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final art = BadgeArt(directory, size: 64);

    final path = await art.pathFor(channels[0]);
    expect(path, isNotNull);
    expect(path, startsWith(directory.path));
    final bytes = File(path!).readAsBytesSync();
    expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(await art.pathFor(channels[0]), path);
    expect(await art.pathFor(channels[1]), isNot(path));
    expect(await const NoChannelArt().pathFor(channels[0]), isNull);
  });
}
