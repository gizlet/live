import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'channel.dart';
import 'environment.dart';
import 'gizlet_media.dart';

enum PlaybackStatus { idle, connecting, playing, error }

class LivePlayer extends ChangeNotifier {
  Channel? channel;
  VideoPlayerController? controller;
  GizletRadio? _radio;
  PlaybackStatus status = PlaybackStatus.idle;
  String? error;
  int _generation = 0;
  bool _fullscreenOverlay = false;

  bool get isActive => status != PlaybackStatus.idle;

  bool isPlaying(Channel other) =>
      channel?.id == other.id && status != PlaybackStatus.idle;

  Future<void> play(Channel next) async {
    final generation = ++_generation;
    _release();
    channel = next;
    status = PlaybackStatus.connecting;
    error = null;
    notifyListeners();

    try {
      if (next.kind == ChannelKind.radio && isGizletDevice()) {
        final radio = GizletRadio();
        _radio = radio;
        await radio
            .start(
              next.url,
              onError: (reason) {
                if (generation != _generation) return;
                _fail(reason);
                notifyListeners();
              },
            )
            .timeout(const Duration(seconds: 20));
      } else {
        final created = VideoPlayerController.networkUrl(
          Uri.parse(next.url),
          videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
        );
        controller = created;
        await created.initialize().timeout(const Duration(seconds: 20));
        if (generation != _generation) return;
        created.addListener(_onControllerChanged);
        await created.play();
      }
      if (generation != _generation) return;
      status = PlaybackStatus.playing;
    } on TimeoutException {
      if (generation != _generation) return;
      _fail('timeout');
    } on MissingPluginException {
      if (generation != _generation) return;
      _fail('unsupported');
    } on UnimplementedError {
      if (generation != _generation) return;
      _fail('unsupported');
    } catch (exception) {
      if (generation != _generation) return;
      _fail(
        exception is PlatformException
            ? (exception.message ?? exception.code)
            : exception.toString(),
      );
    }
    notifyListeners();
  }

  void _onControllerChanged() {
    final value = controller?.value;
    if (value == null || !value.hasError) return;
    _fail(value.errorDescription ?? 'error');
    notifyListeners();
  }

  void _fail(String reason) {
    status = PlaybackStatus.error;
    error = reason;
    _release();
  }

  Future<void> setFullscreenOverlay(bool enabled) async {
    if (!isGizletDevice()) return;
    final current = controller;
    final want =
        enabled &&
        status == PlaybackStatus.playing &&
        current != null &&
        current.value.isInitialized;
    if (_fullscreenOverlay == want) return;
    _fullscreenOverlay = want;
    final applied = await GizletVideoPlayer.setActiveFullscreenOverlay(want);
    if (controller != current) return;
    _fullscreenOverlay = want && applied;
  }

  Future<void> stop() async {
    _generation++;
    _release();
    channel = null;
    status = PlaybackStatus.idle;
    error = null;
    notifyListeners();
  }

  void _release() {
    final radio = _radio;
    _radio = null;
    radio?.dispose().then((_) {}, onError: (Object _) {});
    final previous = controller;
    final hadOverlay = _fullscreenOverlay;
    _fullscreenOverlay = false;
    controller = null;
    if (previous == null) return;
    previous.removeListener(_onControllerChanged);
    if (hadOverlay) {
      GizletVideoPlayer.setActiveFullscreenOverlay(false)
          .then((_) {}, onError: (Object _) {});
    }
    previous.dispose().then((_) {}, onError: (Object _) {});
  }

  @override
  void dispose() {
    _generation++;
    _release();
    super.dispose();
  }
}
