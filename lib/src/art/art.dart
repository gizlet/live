import '../channel.dart';
import 'art_io.dart' if (dart.library.js_interop) 'art_web.dart' as backend;

/// Cover art files for the Gizlet media session.
abstract class ChannelArt {
  /// Absolute path of a PNG for [channel], or null when there is none.
  Future<String?> pathFor(Channel channel);

  /// Channel badges rendered into `$GIZLET_SAVE_DIR/cache/art` on Gizlet
  /// handhelds; nothing elsewhere.
  static ChannelArt create() => backend.createChannelArt();
}

/// No cover art.
class NoChannelArt implements ChannelArt {
  const NoChannelArt();

  @override
  Future<String?> pathFor(Channel channel) async => null;
}
