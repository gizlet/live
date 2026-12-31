import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../channel.dart';
import '../library.dart';
import 'lan_import.dart';
import 'lan_page.dart';

const bool isLanImportSupported = true;

/// Upper bound on request payload size (2 MiB) to protect 512 MB handhelds.
const int maxLanImportBodyBytes = 2 * 1024 * 1024;

// Unambiguous lowercase alphanumeric alphabet (excludes 0/o and 1/i/l).
const _tokenAlphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
const _tokenLength = 8;

Future<LanImportSession> startLanImportServer(
  ChannelLibrary library, {
  bool zh = false,
}) => IoLanImportSession.start(library, zh: zh);

class IoLanImportSession extends LanImportSession {
  IoLanImportSession._(
    this._server, {
    required this.token,
    required List<LanAddress> addresses,
    required this.library,
    required this.zh,
  }) : addresses = List.unmodifiable(addresses) {
    _subscription = _server.listen(_handleRequest, onError: (Object _) {});
  }

  final HttpServer _server;
  final ChannelLibrary library;
  final bool zh;
  @override
  final String token;
  @override
  final List<LanAddress> addresses;

  final _events = StreamController<LanImportEvent>.broadcast();
  StreamSubscription<HttpRequest>? _subscription;
  bool _closed = false;

  @override
  int get port => _server.port;

  @override
  Stream<LanImportEvent> get events => _events.stream;

  /// Starts a temporary `dart:io` HTTP server.
  ///
  /// Optional [bindAddress], [addressProvider], and [token] overrides exist
  /// for deterministic loopback integration tests.
  static Future<LanImportSession> start(
    ChannelLibrary library, {
    bool zh = false,
    InternetAddress? bindAddress,
    Future<List<LanAddress>> Function()? addressProvider,
    String? token,
  }) async {
    final resolvedToken = token ?? _generateToken();
    final rawAddresses = await (addressProvider?.call() ?? _probeInterfaces());
    final addresses = addressProvider != null
        ? List<LanAddress>.from(rawAddresses)
        : selectLanAddresses(rawAddresses);
    if (addresses.isEmpty) {
      return _OfflineLanImportSession(token: resolvedToken);
    }
    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      0,
    );
    return IoLanImportSession._(
      server,
      token: resolvedToken,
      addresses: addresses,
      library: library,
      zh: zh,
    );
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final sub = _subscription;
    _subscription = null;
    await _server.close(force: true);
    await sub?.cancel();
    if (!_events.isClosed) {
      await _events.close();
    }
  }

  void _emit(LanImportEvent event) {
    if (!_closed && !_events.isClosed) {
      _events.add(event);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    _applyCommonHeaders(response);
    try {
      final segments = request.uri.pathSegments;
      if (segments.length == 2 && segments[0] == 's') {
        if (!_constantTimeEquals(segments[1], token)) {
          _writeText(response, HttpStatus.notFound, 'Not found');
          return;
        }
        if (request.method != 'GET' && request.method != 'HEAD') {
          response.headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
          _writeText(
            response,
            HttpStatus.methodNotAllowed,
            'Method not allowed',
          );
          return;
        }
        response.statusCode = HttpStatus.ok;
        response.headers.contentType = ContentType.html;
        response.headers.set(
          'content-security-policy',
          "default-src 'none'; style-src 'unsafe-inline'; "
              "script-src 'unsafe-inline'; connect-src 'self'; "
              "form-action 'self'; frame-ancestors 'none'",
        );
        if (request.method == 'GET') {
          response.write(buildLanImportPage(token: token, defaultZh: zh));
        }
        return;
      }

      if (segments.length == 3 && segments[0] == 'api') {
        if (!_constantTimeEquals(segments[1], token)) {
          _writeJson(response, HttpStatus.notFound, {
            'ok': false,
            'error': 'not_found',
          });
          return;
        }
        if (!_isSameOrigin(request)) {
          _writeJson(response, HttpStatus.forbidden, {
            'ok': false,
            'error': 'forbidden_origin',
          });
          return;
        }
        switch (segments[2]) {
          case 'status':
            await _handleStatus(request, response);
          case 'channel':
            await _handleChannel(request, response);
          case 'm3u':
            await _handleM3u(request, response);
          default:
            _writeJson(response, HttpStatus.notFound, {
              'ok': false,
              'error': 'not_found',
            });
        }
        return;
      }

      _writeText(response, HttpStatus.notFound, 'Not found');
    } on _PayloadTooLarge {
      _writeJson(response, HttpStatus.requestEntityTooLarge, {
        'ok': false,
        'error': 'payload_too_large',
      });
    } on FormatException {
      _writeJson(response, HttpStatus.badRequest, {
        'ok': false,
        'error': 'invalid_json',
      });
    } on Object {
      _writeJson(response, HttpStatus.internalServerError, {
        'ok': false,
        'error': 'internal_error',
      });
    } finally {
      await response.close().catchError((Object _) {});
    }
  }

  Future<void> _handleStatus(HttpRequest request, HttpResponse response) async {
    if (request.method != 'GET') {
      response.headers.set(HttpHeaders.allowHeader, 'GET');
      _writeJson(response, HttpStatus.methodNotAllowed, {
        'ok': false,
        'error': 'method_not_allowed',
      });
      return;
    }
    _writeJson(response, HttpStatus.ok, {'ok': true, ..._countsPayload()});
  }

  Future<void> _handleChannel(
    HttpRequest request,
    HttpResponse response,
  ) async {
    if (request.method != 'POST') {
      response.headers.set(HttpHeaders.allowHeader, 'POST');
      _writeJson(response, HttpStatus.methodNotAllowed, {
        'ok': false,
        'error': 'method_not_allowed',
      });
      return;
    }
    final payload = await _readJsonObject(request);
    final url = payload['url'];
    if (url is! String) {
      _writeJson(response, HttpStatus.badRequest, {
        'ok': false,
        'error': 'invalid_url',
      });
      return;
    }
    final rawName = payload['name'];
    if (rawName != null && rawName is! String) {
      _writeJson(response, HttpStatus.badRequest, {
        'ok': false,
        'error': 'invalid_name',
      });
      return;
    }
    final rawKind = payload['kind'];
    final ChannelKind? kind;
    switch (rawKind) {
      case null || '' || 'auto':
        kind = null;
      case 'tv':
        kind = ChannelKind.tv;
      case 'radio':
        kind = ChannelKind.radio;
      default:
        _writeJson(response, HttpStatus.badRequest, {
          'ok': false,
          'error': 'invalid_kind',
        });
        return;
    }

    final result = await library.addStream(
      url: url,
      name: rawName ?? '',
      kind: kind,
    );
    switch (result.status) {
      case AddChannelStatus.added:
        final channel = result.channel!;
        _emit(LanChannelAdded(channel));
        _writeJson(response, HttpStatus.ok, {
          'ok': true,
          'channel': {
            'id': channel.id,
            'name': channel.name,
            'kind': channel.kind.name,
          },
          ..._countsPayload(),
        });
      case AddChannelStatus.invalidUrl:
        _writeJson(response, HttpStatus.badRequest, {
          'ok': false,
          'error': 'invalid_url',
        });
      case AddChannelStatus.duplicate:
        _writeJson(response, HttpStatus.conflict, {
          'ok': false,
          'error': 'duplicate',
        });
    }
  }

  Future<void> _handleM3u(HttpRequest request, HttpResponse response) async {
    if (request.method != 'POST') {
      response.headers.set(HttpHeaders.allowHeader, 'POST');
      _writeJson(response, HttpStatus.methodNotAllowed, {
        'ok': false,
        'error': 'method_not_allowed',
      });
      return;
    }
    final payload = await _readJsonObject(request);
    final content = payload['content'];
    if (content is! String || content.trim().isEmpty) {
      _writeJson(response, HttpStatus.badRequest, {
        'ok': false,
        'error': 'empty_playlist',
      });
      return;
    }
    final rawFallback = payload['fallback'];
    final ChannelKind fallback;
    switch (rawFallback) {
      case null || '' || 'tv':
        fallback = ChannelKind.tv;
      case 'radio':
        fallback = ChannelKind.radio;
      default:
        _writeJson(response, HttpStatus.badRequest, {
          'ok': false,
          'error': 'invalid_kind',
        });
        return;
    }

    final summary = await library.importM3u(content, fallback: fallback);
    if (!summary.isEmpty) {
      _emit(LanPlaylistImported(summary));
    }
    _writeJson(response, HttpStatus.ok, {
      'ok': true,
      'summary': {
        'addedTv': summary.addedTv,
        'addedRadio': summary.addedRadio,
        'movedToTv': summary.movedToTv,
        'movedToRadio': summary.movedToRadio,
      },
      ..._countsPayload(),
    });
  }

  Map<String, Object> _countsPayload() => {
    'tv': library.channels(ChannelKind.tv).length,
    'radio': library.channels(ChannelKind.radio).length,
    'custom': library.customCount,
  };
}

Future<List<LanAddress>> _probeInterfaces() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    return [
      for (final iface in interfaces)
        for (final addr in iface.addresses)
          LanAddress(interfaceName: iface.name, address: addr.address),
    ];
  } on SocketException {
    return const [];
  }
}

String _generateToken() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < _tokenLength; i++) {
    buffer.write(_tokenAlphabet[random.nextInt(_tokenAlphabet.length)]);
  }
  return buffer.toString();
}

bool _constantTimeEquals(String a, String b) {
  final aBytes = utf8.encode(a);
  final bBytes = utf8.encode(b);
  if (aBytes.length != bBytes.length) return false;
  var diff = 0;
  for (var i = 0; i < aBytes.length; i++) {
    diff |= aBytes[i] ^ bBytes[i];
  }
  return diff == 0;
}

bool _isSameOrigin(HttpRequest request) {
  final secFetchSite = request.headers.value('sec-fetch-site')?.toLowerCase();
  if (secFetchSite == 'cross-site') return false;
  final origin = request.headers.value('origin');
  if (origin == null || origin.isEmpty) return true;
  final host = request.headers.value(HttpHeaders.hostHeader);
  if (host == null || host.isEmpty) return false;
  final originUri = Uri.tryParse(origin);
  if (originUri == null ||
      originUri.scheme != 'http' ||
      originUri.host.isEmpty ||
      originUri.userInfo.isNotEmpty ||
      originUri.path.isNotEmpty ||
      originUri.hasQuery ||
      originUri.hasFragment) {
    return false;
  }
  final originAuthority = originUri.hasPort
      ? '${originUri.host}:${originUri.port}'
      : originUri.host;
  return originAuthority.toLowerCase() == host.toLowerCase();
}

class _PayloadTooLarge implements Exception {
  const _PayloadTooLarge();
}

Future<Map<String, dynamic>> _readJsonObject(HttpRequest request) async {
  final contentLength = request.contentLength;
  if (contentLength > maxLanImportBodyBytes) throw const _PayloadTooLarge();
  final builder = BytesBuilder(copy: false);
  await for (final chunk in request) {
    if (builder.length + chunk.length > maxLanImportBodyBytes) {
      throw const _PayloadTooLarge();
    }
    builder.add(chunk);
  }
  final decoded = jsonDecode(utf8.decode(builder.takeBytes()));
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Expected a JSON object.');
  }
  return decoded;
}

void _applyCommonHeaders(HttpResponse response) {
  response.headers.set('cache-control', 'no-store');
  response.headers.set('x-content-type-options', 'nosniff');
  response.headers.set('referrer-policy', 'no-referrer');
  response.headers.set('x-frame-options', 'DENY');
}

void _writeText(HttpResponse response, int statusCode, String body) {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.text;
  response.write(body);
}

void _writeJson(
  HttpResponse response,
  int statusCode,
  Map<String, Object?> payload,
) {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.json;
  response.write(jsonEncode(payload));
}

class _OfflineLanImportSession extends LanImportSession {
  _OfflineLanImportSession({required this.token});

  @override
  final String token;

  @override
  int get port => 0;

  @override
  List<LanAddress> get addresses => const [];

  @override
  Stream<LanImportEvent> get events => const Stream.empty();

  @override
  Future<void> close() async {}
}
