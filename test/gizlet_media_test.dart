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
}
