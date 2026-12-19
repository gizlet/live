import 'dart:async';

import 'package:flutter_gizlet/media.dart';

import 'art/art.dart';
import 'channel.dart';
import 'library.dart';
import 'player.dart';
import 'ui/strings.dart';

/// Tells Gizlet OS what Live plays, for the FN menu, the Now Playing page and
/// background playback, and carries out the commands it sends back.
///
/// The channel's name is the title, its tagline (group or genre) the subtitle,
/// its badge the cover. The list is the channels of the same kind, so
/// previous, next and choosing an item switch channels. Streams are live
/// (duration 0). Live streams can't pause, so a pause from the system stops
/// the stream but keeps the channel, and play tunes it in again.
class LiveMediaSession {
  LiveMediaSession({
    required this.library,
    required this.player,
    GizletMediaSession? session,
    ChannelArt? art,
  }) : session = session ?? GizletMediaSession(),
       art = art ?? ChannelArt.create();

  final ChannelLibrary library;
  final LivePlayer player;
  final GizletMediaSession session;
  final ChannelArt art;

  static const actions = {
    MediaAction.play,
    MediaAction.pause,
    MediaAction.next,
    MediaAction.previous,
    MediaAction.skipTo,
    MediaAction.stop,
  };

  StreamSubscription<MediaCommand>? _commands;

  /// The channel a system pause stopped, to tune in again on play.
  Channel? _paused;

  /// Set while a pause stops the player, so the stop isn't taken as the user's.
  bool _pausing = false;

  bool _started = false;
  Future<void> _syncing = Future.value();
  String? _infoKey;
  MediaState? _state;

  void start() {
    if (_started) return;
    _started = true;
    player.addListener(_onChanged);
    library.addListener(_onChanged);
    _commands = session.commands.listen(handle);
    _onChanged();
  }

  Future<void> dispose() async {
    if (!_started) return;
    _started = false;
    player.removeListener(_onChanged);
    library.removeListener(_onChanged);
    await _commands?.cancel();
    _commands = null;
    await _syncing;
    if (_state != null) await session.end();
  }

  /// Whether a stream is connecting or playing (not idle, not failed).
  bool get _streaming =>
      player.status == PlaybackStatus.connecting ||
      player.status == PlaybackStatus.playing;

  /// Carries out a command from the system.
  Future<void> handle(MediaCommand command) async {
    switch (command) {
      case MediaPlay():
        // A failed stream is tried again.
        final channel = _streaming
            ? null
            : _paused ?? player.channel ?? library.byId(library.lastPlayedId);
        if (channel != null) await _tune(channel);
      case MediaPause():
        final channel = player.channel;
        if (channel == null || !_streaming) return;
        _paused = channel;
        _pausing = true;
        try {
          await player.stop();
        } finally {
          _pausing = false;
        }
        _onChanged();
      case MediaStop():
        _paused = null;
        await player.stop();
        _onChanged();
      case MediaNext():
        await _step(1);
      case MediaPrevious():
        await _step(-1);
      case MediaSkipTo(:final index):
        final current = player.channel ?? _paused;
        if (current == null) return;
        final channels = library.channels(current.kind);
        if (index < 0 || index >= channels.length) return;
        await _tune(channels[index]);
      case MediaSeek():
        // Live streams have no position to seek to.
        break;
    }
  }

  Future<void> _step(int step) async {
    final current = player.channel ?? _paused;
    if (current == null) return;
    final channels = library.channels(current.kind);
    if (channels.isEmpty) return;
    final index = channels.indexWhere((channel) => channel.id == current.id);
    final next = index < 0
        ? 0
        : (index + step + channels.length) % channels.length;
    await _tune(channels[next]);
  }

  Future<void> _tune(Channel channel) async {
    _paused = null;
    unawaited(library.markPlayed(channel));
    await player.play(channel);
  }

  void _onChanged() {
    if (!_started) return;
    // The player notifying during a pause is not the user stopping.
    if (!_pausing && player.isActive) _paused = null;
    // Keep a paused channel aligned with deletions and reclassifications.
    final paused = _paused;
    if (paused != null) {
      _paused = library.byId(paused.id);
    }
    _syncing = _syncing.then((_) => _sync()).catchError((Object _) {});
  }

  Future<void> _sync() async {
    if (!_started) return;
    final channel = player.channel ?? _paused;
    final state = switch (player.status) {
      PlaybackStatus.connecting || PlaybackStatus.playing => MediaState.playing,
      PlaybackStatus.idle when _paused != null => MediaState.paused,
      _ => MediaState.stopped,
    };

    if (channel == null) {
      if (_state != null && _state != MediaState.stopped) {
        _state = MediaState.stopped;
        await session.setState(MediaState.stopped);
      }
      return;
    }

    final channels = library.channels(channel.kind);
    final index = channels.indexWhere((item) => item.id == channel.id);

    if (_state == null) await session.setActions(actions);

    final infoKey = '${channel.id}|${channel.name}|${channel.subtitle}';
    if (infoKey != _infoKey) {
      _infoKey = infoKey;
      final cover = await art.pathFor(channel);
      await session.setInfo(
        MediaInfo(
          title: channel.name,
          artist: channel.subtitle,
          artPath: cover,
          duration: Duration.zero,
        ),
      );
    }
    // The runner only sends the list and the index when they changed.
    await session.setList(strings.channels, [
      for (final item in channels)
        MediaItem(title: item.name, subtitle: item.subtitle),
    ]);
    await session.setCurrent(index < 0 ? null : index);

    if (state != _state) {
      _state = state;
      await session.setState(state);
    }
  }
}
