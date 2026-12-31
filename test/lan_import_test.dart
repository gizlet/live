import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/lan_import/lan_import.dart';
import 'package:gizlet_live/src/lan_import/lan_import_io.dart';
import 'package:gizlet_live/src/lan_import/lan_page.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/presets.dart';

import 'memory_storage.dart';

Future<({int status, HttpHeaders headers, String body})> _request(
  HttpClient client,
  String method,
  Uri uri, {
  Map<String, String>? headers,
  String? body,
}) async {
  final req = await client.openUrl(method, uri);
  headers?.forEach(req.headers.set);
  if (body != null) {
    final bytes = utf8.encode(body);
    req.headers.contentLength = bytes.length;
    req.add(bytes);
  }
  final res = await req.close();
  final text = await utf8.decodeStream(res);
  return (status: res.statusCode, headers: res.headers, body: text);
}

void main() {
  test('selectLanAddresses filters virtual/link-local links and ranks LAN', () {
    final selected = selectLanAddresses(const [
      LanAddress(interfaceName: 'lo', address: '127.0.0.1'),
      LanAddress(interfaceName: 'usb0', address: '169.254.12.7'),
      LanAddress(interfaceName: 'tun-usb0', address: '10.199.0.2'),
      LanAddress(interfaceName: 'tailscale0', address: '100.100.1.2'),
      LanAddress(interfaceName: 'docker0', address: '172.17.0.1'),
      LanAddress(interfaceName: 'utun4', address: '10.8.0.2'),
      LanAddress(interfaceName: 'awdl0', address: '192.168.99.9'),
      LanAddress(interfaceName: 'eth0', address: '192.168.50.18'),
      LanAddress(interfaceName: 'wlan0', address: '192.168.1.42'),
      LanAddress(interfaceName: 'usb0', address: '192.168.2.5'),
      LanAddress(interfaceName: 'enx001122', address: '192.168.1.42'),
      LanAddress(interfaceName: 'wlan1', address: '100.64.0.9'),
    ]);

    expect(selected, const [
      LanAddress(interfaceName: 'wlan0', address: '192.168.1.42'),
      LanAddress(interfaceName: 'eth0', address: '192.168.50.18'),
      LanAddress(interfaceName: 'usb0', address: '192.168.2.5'),
      LanAddress(interfaceName: 'wlan1', address: '100.64.0.9'),
    ]);

    expect(
      selectLanAddresses(const [
        LanAddress(interfaceName: 'lo', address: '127.0.0.1'),
        LanAddress(interfaceName: 'usb0', address: '169.254.42.10'),
        LanAddress(interfaceName: 'tun-usb0', address: '10.199.0.2'),
        LanAddress(interfaceName: 'wg0', address: '10.0.0.2'),
      ]),
      isEmpty,
    );
  });

  test('buildLanImportPage is offline self-contained with 4 locales', () {
    final html = buildLanImportPage(token: 'k7m2p9x4', defaultZh: true);
    expect(html, contains('k7m2p9x4'));
    expect(html, contains("'zh-CN'"));
    expect(html, contains("'zh-TW'"));
    expect(html, contains("'en'"));
    expect(html, contains("'ja'"));
    expect(html, isNot(contains('<script src=')));
    expect(html, isNot(contains('<link ')));
    expect(html, isNot(contains('@import')));
  });

  test(
    'offline session binds no socket when no LAN address is available',
    () async {
      final library = ChannelLibrary(MemoryStorage());
      addTearDown(library.dispose);

      final session = await IoLanImportSession.start(
        library,
        addressProvider: () async => const [],
      );
      addTearDown(session.close);

      expect(session.addresses, isEmpty);
      expect(session.port, 0);
    },
  );

  test(
    'LAN HTTP server handles pages, channels, M3U, security, and close',
    () async {
      final storage = MemoryStorage();
      final library = ChannelLibrary(storage);
      await library.load();
      final session = await IoLanImportSession.start(
        library,
        zh: true,
        bindAddress: InternetAddress.loopbackIPv4,
        addressProvider: () async => const [
          LanAddress(interfaceName: 'lo0', address: '127.0.0.1'),
        ],
        token: 'k7m2p9x4',
      );
      final events = <LanImportEvent>[];
      final sub = session.events.listen(events.add);
      final client = HttpClient();
      addTearDown(() async {
        client.close(force: true);
        await sub.cancel();
        await session.close();
        library.dispose();
      });

      final base = Uri.parse('http://127.0.0.1:${session.port}');

      // Unknown paths and wrong tokens return 404.
      expect((await _request(client, 'GET', base.resolve('/'))).status, 404);
      expect(
        (await _request(client, 'GET', base.resolve('/s/wrongtok'))).status,
        404,
      );
      expect(
        (await _request(
          client,
          'GET',
          base.resolve('/api/wrongtok/status'),
        )).status,
        404,
      );

      // Valid token serves the offline mobile page with strict headers.
      final page = await _request(client, 'GET', base.resolve('/s/k7m2p9x4'));
      expect(page.status, 200);
      expect(page.headers.contentType?.mimeType, 'text/html');
      expect(page.headers.value('cache-control'), 'no-store');
      expect(page.headers.value('x-content-type-options'), 'nosniff');
      expect(page.headers.value('x-frame-options'), 'DENY');
      expect(
        page.headers.value('content-security-policy'),
        contains("default-src 'none'"),
      );
      expect(page.body, contains('Gizlet Live'));

      final head = await _request(client, 'HEAD', base.resolve('/s/k7m2p9x4'));
      expect(head.status, 200);
      expect(head.body, isEmpty);

      // Status endpoint reports current library counts.
      final status = await _request(
        client,
        'GET',
        base.resolve('/api/k7m2p9x4/status'),
      );
      expect(status.status, 200);
      final statusJson = jsonDecode(status.body) as Map<String, dynamic>;
      expect(statusJson['ok'], isTrue);
      expect(statusJson['tv'], library.channels(ChannelKind.tv).length);
      expect(statusJson['radio'], library.channels(ChannelKind.radio).length);
      expect(statusJson['custom'], 0);

      // Add a single TV channel with same-origin header.
      final addTv = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {
          HttpHeaders.contentTypeHeader: 'application/json',
          'origin': 'http://127.0.0.1:${session.port}',
        },
        body: jsonEncode({
          'url': 'https://example.com/cctv1.m3u8',
          'name': 'CCTV-1',
          'kind': 'auto',
        }),
      );
      expect(addTv.status, 200);
      final addTvJson = jsonDecode(addTv.body) as Map<String, dynamic>;
      expect(addTvJson['ok'], isTrue);
      expect((addTvJson['channel'] as Map)['kind'], 'tv');
      expect(
        storage.values['library'],
        contains('https://example.com/cctv1.m3u8'),
      );

      // Auto-detects audio-only stream as radio and defaults name to host.
      final addRadio = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({'url': 'https://radio.example.com/live.aac'}),
      );
      expect(addRadio.status, 200);
      final addRadioJson = jsonDecode(addRadio.body) as Map<String, dynamic>;
      expect((addRadioJson['channel'] as Map)['kind'], 'radio');
      expect((addRadioJson['channel'] as Map)['name'], 'radio.example.com');

      // Duplicate and invalid URLs return clear errors.
      final dup = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({'url': 'https://example.com/cctv1.m3u8'}),
      );
      expect(dup.status, 409);
      expect((jsonDecode(dup.body) as Map)['error'], 'duplicate');

      final dupPreset = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({'url': presetChannels.first.url}),
      );
      expect(dupPreset.status, 409);

      final invalid = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({'url': 'ftp://bad.example.com/stream'}),
      );
      expect(invalid.status, 400);
      expect((jsonDecode(invalid.body) as Map)['error'], 'invalid_url');

      // Import M3U (including UTF-8 BOM), then reclassify to radio.
      final m3uRes = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/m3u'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({
          'content':
              '\uFEFF#EXTINF:-1,News HD\n'
              'https://example.com/news.m3u8\n'
              '#EXTINF:-1 group-title="音乐广播",Music FM\n'
              'https://example.com/music.m3u8\n',
          'fallback': 'tv',
        }),
      );
      expect(m3uRes.status, 200);
      final m3uJson = jsonDecode(m3uRes.body) as Map<String, dynamic>;
      expect((m3uJson['summary'] as Map)['addedTv'], 1);
      expect((m3uJson['summary'] as Map)['addedRadio'], 1);

      final moveRes = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/m3u'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({
          'content': '#EXTINF:-1,News HD\nhttps://example.com/news.m3u8\n',
          'fallback': 'radio',
        }),
      );
      expect(moveRes.status, 200);
      expect(
        ((jsonDecode(moveRes.body) as Map)['summary'] as Map)['movedToRadio'],
        1,
      );

      final emptyM3u = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/m3u'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({'content': '   '}),
      );
      expect(emptyM3u.status, 400);

      // Cross-origin and cross-site requests are rejected with 403.
      final evilOrigin = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {
          HttpHeaders.contentTypeHeader: 'application/json',
          'origin': 'https://evil.example',
        },
        body: jsonEncode({'url': 'https://example.com/evil.m3u8'}),
      );
      expect(evilOrigin.status, 403);

      final crossSite = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/channel'),
        headers: {
          HttpHeaders.contentTypeHeader: 'application/json',
          'sec-fetch-site': 'cross-site',
        },
        body: jsonEncode({'url': 'https://example.com/evil2.m3u8'}),
      );
      expect(crossSite.status, 403);

      // Oversized payloads are aborted with 413.
      final huge = await _request(
        client,
        'POST',
        base.resolve('/api/k7m2p9x4/m3u'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: '{"content":"${'a' * (maxLanImportBodyBytes + 64)}"}',
      );
      expect(huge.status, 413);

      // Events streamed to handheld UI.
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(4));
      expect(events[0], isA<LanChannelAdded>());
      expect(events[1], isA<LanChannelAdded>());
      expect(events[2], isA<LanPlaylistImported>());
      expect(events[3], isA<LanPlaylistImported>());

      // Closing tears down the listening socket immediately.
      final closedPort = session.port;
      await session.close();
      expect(
        () => Socket.connect(InternetAddress.loopbackIPv4, closedPort),
        throwsA(isA<SocketException>()),
      );
    },
  );
}
