import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/gizlet_media.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps live playback at the live edge when asked to seek', () async {
    const channel = MethodChannel('flutter-pi/gstreamerVideoPlayer');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final player = GizletVideoPlayer();
    await player.seekTo(7, Duration.zero);
    await player.play(7);
    await player.pause(7);
    await player.seekTo(7, const Duration(seconds: 30));

    expect(calls, ['play', 'pause']);
  });

  test('builds a zero-copy DMABuf-friendly GStreamer pipeline', () {
    final pipeline = GizletVideoPlayer.pipelineFor(
      'https://example.com/live.m3u8',
    );
    expect(pipeline, contains('uridecodebin3 name=src'));
    expect(pipeline, contains('appsink sync=true name=sink'));
    expect(pipeline, contains('autoaudiosink'));
    expect(pipeline, isNot(contains('videoconvert')));
    expect(pipeline, isNot(contains('! video/x-raw !')));
  });

  test(
    'invokes setFullscreenOverlay and degrades cleanly when unsupported',
    () async {
      const channel = MethodChannel('flutter-pi/gstreamerVideoPlayer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <(String, Object?)>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add((call.method, call.arguments));
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      expect(await GizletVideoPlayer.setFullscreenOverlay(9, true), isTrue);
      expect(calls, hasLength(1));
      expect(calls.single.$1, 'setFullscreenOverlay');
      expect(calls.single.$2, [9, true]);

      messenger.setMockMethodCallHandler(channel, (call) async {
        throw MissingPluginException('unsupported');
      });
      expect(await GizletVideoPlayer.setFullscreenOverlay(9, true), isFalse);
    },
  );
}
