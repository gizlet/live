import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// `video_player` on Gizlet handhelds, through the flutter-pi runner's
/// GStreamer video plugin and the media libraries in the Gizlet runtime.
///
/// flutter-pi's default pipeline renders video only, so each player gets a
/// pipeline that also sends the sound to ALSA.
class GizletVideoPlayer extends VideoPlayerPlatform {
  static const _channel = MethodChannel('flutter-pi/gstreamerVideoPlayer');
  static int? _activePlayerId;

  static void register() => VideoPlayerPlatform.instance = GizletVideoPlayer();

  /// A GStreamer pipeline description for [uri]: zero-copy DMA-BUF video
  /// straight to flutter-pi's appsink (falling back to system memory when
  /// needed), and sound to the default audio output.
  static String pipelineFor(String uri) {
    final quoted = uri.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    return 'uridecodebin3 name=src uri="$quoted" '
        '! queue max-size-buffers=4 max-size-bytes=0 max-size-time=0 '
        '! appsink sync=true name=sink '
        'src. ! audio/x-raw ! queue ! audioconvert ! audioresample ! autoaudiosink';
  }

  /// Requests direct DRM fullscreen video overlay presentation for [playerId].
  /// Returns false gracefully on runners that do not support the extension.
  static Future<bool> setFullscreenOverlay(int playerId, bool enabled) async {
    try {
      return await _channel.invokeMethod<bool>('setFullscreenOverlay', [
            playerId,
            enabled,
          ]) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Requests direct DRM fullscreen overlay for the currently active video
  /// player instance, if any.
  static Future<bool> setActiveFullscreenOverlay(bool enabled) async {
    final id = _activePlayerId;
    if (id == null) return false;
    return setFullscreenOverlay(id, enabled);
  }

  @override
  Future<void> init() => _channel.invokeMethod<void>('initialize');

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) =>
      _create(options.dataSource);

  @override
  // ignore: deprecated_member_use
  Future<int?> create(DataSource dataSource) => _create(dataSource);

  Future<int?> _create(DataSource source) async {
    final uri = source.uri;
    if (uri == null) {
      throw UnsupportedError('Gizlet plays network and file URIs only.');
    }
    final id = await _channel.invokeMethod<int>('create', [
      null,
      null,
      null,
      null,
      source.httpHeaders.isEmpty ? null : source.httpHeaders,
      pipelineFor(uri),
    ]);
    if (id != null) {
      _activePlayerId = id;
    }
    return id;
  }

  @override
  Future<void> dispose(int playerId) {
    if (_activePlayerId == playerId) {
      _activePlayerId = null;
    }
    return _channel.invokeMethod<void>('dispose', playerId);
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      EventChannel('flutter.io/videoPlayer/videoEvents$playerId')
          .receiveBroadcastStream()
          .map((event) => _videoEvent(event as Map<Object?, Object?>));

  static VideoEvent _videoEvent(Map<Object?, Object?> event) {
    switch (event['event']) {
      case 'initialized':
        return VideoEvent(
          eventType: VideoEventType.initialized,
          duration: Duration(milliseconds: event['duration']! as int),
          size: Size(
            (event['width']! as int).toDouble(),
            (event['height']! as int).toDouble(),
          ),
        );
      case 'completed':
        return VideoEvent(eventType: VideoEventType.completed);
      case 'bufferingStart':
        return VideoEvent(eventType: VideoEventType.bufferingStart);
      case 'bufferingEnd':
        return VideoEvent(eventType: VideoEventType.bufferingEnd);
      case 'bufferingUpdate':
        final ranges = (event['values'] as List<Object?>? ?? const [])
            .whereType<List<Object?>>()
            .map(
              (range) => DurationRange(
                Duration(milliseconds: range[0]! as int),
                Duration(milliseconds: range[1]! as int),
              ),
            )
            .toList();
        return VideoEvent(
          eventType: VideoEventType.bufferingUpdate,
          buffered: ranges,
        );
      default:
        return VideoEvent(eventType: VideoEventType.unknown);
    }
  }

  @override
  Future<void> setLooping(int playerId, bool looping) =>
      _channel.invokeMethod<void>('setLooping', [playerId, looping]);

  @override
  Future<void> play(int playerId) =>
      _channel.invokeMethod<void>('play', playerId);

  @override
  Future<void> pause(int playerId) =>
      _channel.invokeMethod<void>('pause', playerId);

  @override
  Future<void> setVolume(int playerId, double volume) =>
      _channel.invokeMethod<void>('setVolume', [playerId, volume]);

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) =>
      _channel.invokeMethod<void>('setPlaybackSpeed', [playerId, speed]);

  @override
  Future<Duration> getPosition(int playerId) async => Duration(
    milliseconds:
        await _channel.invokeMethod<int>('getPosition', playerId) ?? 0,
  );

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      Texture(textureId: options.playerId);

  @override
  // ignore: deprecated_member_use
  Widget buildView(int playerId) => Texture(textureId: playerId);

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> setAllowBackgroundPlayback(bool allowBackgroundPlayback) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Future<void> setWebOptions(
    int playerId,
    VideoPlayerWebOptions options,
  ) async {}
}

/// Plays an audio-only stream through the flutter-pi runner's GStreamer audio
/// plugin, which speaks the audioplayers protocol. flutter-pi's video plugin
/// needs video frames, which radio does not have.
class GizletRadio {
  GizletRadio() : id = 'gizlet-live-${_next++}';

  static const _channel = MethodChannel('xyz.luan/audioplayers');
  static var _next = 0;

  final String id;
  StreamSubscription<Object?>? _events;

  Map<String, Object?> _args([Map<String, Object?> extra = const {}]) => {
    'playerId': id,
    ...extra,
  };

  /// Starts [url]. Completes when the stream plays; later errors go to
  /// [onError].
  Future<void> start(
    String url, {
    required ValueChanged<String> onError,
  }) async {
    final prepared = Completer<void>();
    await _channel.invokeMethod<void>('create', _args());
    _events = EventChannel('xyz.luan/audioplayers/events/$id')
        .receiveBroadcastStream()
        .listen(
          (event) {
            if (event is Map &&
                event['event'] == 'audio.onPrepared' &&
                event['value'] == true &&
                !prepared.isCompleted) {
              prepared.complete();
            }
          },
          onError: (Object error) {
            final message = error is PlatformException
                ? (error.message ?? error.code)
                : error.toString();
            if (prepared.isCompleted) {
              onError(message);
            } else {
              prepared.completeError(error);
            }
          },
        );
    await _channel.invokeMethod<void>(
      'setSourceUrl',
      _args({'url': url, 'isLocal': false}),
    );
    await _channel.invokeMethod<void>('resume', _args());
    await prepared.future;
  }

  Future<void> dispose() async {
    await _events?.cancel();
    _events = null;
    await _channel.invokeMethod<void>('dispose', _args());
  }
}
