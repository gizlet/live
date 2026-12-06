import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../channel.dart';
import '../library.dart';
import '../player.dart';
import 'strings.dart';
import 'theme.dart';
import 'visuals.dart';

class ChannelBrowser extends StatefulWidget {
  const ChannelBrowser({
    super.key,
    required this.kind,
    required this.library,
    required this.player,
    required this.onFullscreen,
    required this.onToast,
    this.showVideo = true,
  });

  final ChannelKind kind;
  final bool showVideo;
  final ChannelLibrary library;
  final LivePlayer player;
  final VoidCallback onFullscreen;
  final ValueChanged<String> onToast;

  @override
  State<ChannelBrowser> createState() => _ChannelBrowserState();
}

class _ChannelBrowserState extends State<ChannelBrowser> {
  final nodes = <String, FocusNode>{};
  String? focusedId;
  String? armedDeleteId;

  LivePlayer get player => widget.player;

  FocusNode nodeFor(String key) =>
      nodes.putIfAbsent(key, () => FocusNode(debugLabel: key));

  @override
  void didUpdateWidget(ChannelBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    final playing = player.channel;
    if (!oldWidget.showVideo && widget.showVideo && playing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nodes[playing.id]?.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void play(Channel channel) {
    final current = player.channel?.id == channel.id;
    if (current && player.status != PlaybackStatus.error) {
      if (channel.kind == ChannelKind.tv) {
        if (player.status == PlaybackStatus.playing) widget.onFullscreen();
      } else {
        player.stop();
      }
      return;
    }
    player.play(channel);
    widget.library.markPlayed(channel);
  }

  Future<void> delete(Channel channel, List<Channel> channels) async {
    if (armedDeleteId != channel.id) {
      setState(() => armedDeleteId = channel.id);
      widget.onToast(strings.deleteHint);
      return;
    }
    final index = channels.indexWhere((item) => item.id == channel.id);
    if (player.channel?.id == channel.id) await player.stop();
    await widget.library.remove(channel);
    if (!mounted) return;
    setState(() => armedDeleteId = null);
    widget.onToast(strings.removed(channel.name));
    final remaining = widget.library.channels(widget.kind);
    if (remaining.isEmpty) return;
    final next = remaining[index.clamp(0, remaining.length - 1)];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nodes[next.id]?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final channels = widget.library.channels(widget.kind);
    final live = {for (final channel in channels) channel.id};
    nodes.removeWhere((key, node) {
      final id = key.startsWith('delete:') ? key.substring(7) : key;
      if (live.contains(id)) return false;
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
      return true;
    });
    Channel? focused;
    for (final channel in channels) {
      if (channel.id == focusedId) focused = channel;
    }
    focused ??= player.channel?.kind == widget.kind
        ? player.channel
        : (channels.isEmpty ? null : channels.first);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 250,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                  child: Text(
                    strings.channelCount(channels.length),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Palette.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(2, 2, 2, 12),
                    itemCount: channels.length,
                    itemBuilder: (context, index) =>
                        _row(channels[index], channels),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: focused == null
                ? const SizedBox.shrink()
                : widget.kind == ChannelKind.tv
                ? _TvPanel(
                    focused: focused,
                    player: player,
                    showVideo: widget.showVideo,
                  )
                : _RadioPanel(focused: focused, player: player),
          ),
        ],
      ),
    );
  }

  Widget _row(Channel channel, List<Channel> channels) {
    final current = player.channel?.id == channel.id;
    Widget? trailing;
    if (current) {
      trailing = switch (player.status) {
        PlaybackStatus.connecting => const SizedBox.square(
          dimension: 12,
          child: CircularProgressIndicator(strokeWidth: 1.6),
        ),
        PlaybackStatus.error => const Icon(
          Icons.error_outline_rounded,
          size: 15,
          color: Palette.live,
        ),
        _ => const EqualizerBars(color: Palette.success),
      };
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: FocusCard(
              focusNode: nodeFor(channel.id),
              color: current
                  ? Palette.raised.withValues(alpha: 0.75)
                  : Palette.surface.withValues(alpha: 0.85),
              padding: const EdgeInsets.fromLTRB(7, 6, 10, 6),
              onFocus: (value) {
                if (value && focusedId != channel.id) {
                  setState(() => focusedId = channel.id);
                }
              },
              onActivate: () => play(channel),
              child: Row(
                children: [
                  ChannelBadge(channel: channel, size: 32),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: current ? Colors.white : Palette.text,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          channel.custom
                              ? '${strings.custom} · ${channel.subtitle}'
                              : channel.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 6), trailing],
                ],
              ),
            ),
          ),
          if (channel.custom) ...[
            const SizedBox(width: 5),
            FocusCard(
              focusNode: nodeFor('delete:${channel.id}'),
              padding: const EdgeInsets.all(9),
              radius: 10,
              borderColor: Palette.live,
              color: armedDeleteId == channel.id
                  ? Palette.live.withValues(alpha: 0.35)
                  : Palette.surface.withValues(alpha: 0.85),
              onFocus: (value) {
                if (!value && armedDeleteId == channel.id) {
                  setState(() => armedDeleteId = null);
                }
              },
              onActivate: () => delete(channel, channels),
              child: Icon(
                Icons.delete_outline_rounded,
                size: 16,
                color: armedDeleteId == channel.id
                    ? Colors.white
                    : Palette.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String errorText(String? error) => switch (error) {
  'timeout' => strings.timeout,
  'unsupported' => strings.unsupported,
  null || '' => strings.failed,
  _ => '${strings.failed} · $error',
};

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.channel,
    required this.player,
    this.center = false,
  });

  final Channel channel;
  final LivePlayer player;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final current = player.channel?.id == channel.id;
    final children = <Widget>[];
    const style = TextStyle(fontSize: 11.5, color: Palette.muted);
    if (!current) {
      children.addAll([
        const ButtonGlyph('A', color: Palette.success),
        const SizedBox(width: 6),
        Text(strings.pressToPlay, style: style),
      ]);
    } else {
      switch (player.status) {
        case PlaybackStatus.connecting:
          children.addAll([
            const SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator(strokeWidth: 1.6),
            ),
            const SizedBox(width: 8),
            Text(strings.connecting, style: style),
          ]);
        case PlaybackStatus.error:
          children.addAll([
            const Icon(
              Icons.error_outline_rounded,
              size: 14,
              color: Palette.live,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${errorText(player.error)} · ${strings.pressToRetry}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(color: Palette.live),
              ),
            ),
          ]);
        case PlaybackStatus.playing:
        case PlaybackStatus.idle:
          children.addAll([
            const LivePill(),
            const SizedBox(width: 8),
            Text(
              channel.kind == ChannelKind.tv
                  ? strings.pressForFullscreen
                  : strings.pressToStop,
              style: style,
            ),
          ]);
      }
    }
    return Row(
      mainAxisAlignment: center
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: children,
    );
  }
}

class LivePill extends StatelessWidget {
  const LivePill({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Palette.live,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            strings.live,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gradient artwork shown before a channel's video is available.
class ChannelPoster extends StatelessWidget {
  const ChannelPoster({super.key, required this.channel, this.overlay});

  final Channel channel;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final color = Color(channel.color);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.lerp(color, Palette.background, 0.35)!,
            Color.lerp(color, Palette.background, 0.85)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            bottom: -40,
            child: Icon(
              channel.kind == ChannelKind.tv
                  ? Icons.live_tv_rounded
                  : Icons.radio_rounded,
              size: 170,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChannelBadge(channel: channel, size: 64),
                if (overlay != null) ...[const SizedBox(height: 12), overlay!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows the live video. The app never pauses a stream, and browsers pause a
/// video element when it moves in the DOM, so a new surface resumes playback.
class VideoSurface extends StatefulWidget {
  const VideoSurface({super.key, required this.controller});

  final VideoPlayerController controller;

  @override
  State<VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<VideoSurface> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 200), () {
      if (mounted && widget.controller.value.isInitialized) {
        widget.controller.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return RepaintBoundary(
      child: ColoredBox(
        color: Colors.black,
        child: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) {
            final ratio = value.isInitialized && value.aspectRatio > 0
                ? value.aspectRatio
                : 16 / 9;
            return Stack(
              alignment: Alignment.center,
              children: [
                AspectRatio(aspectRatio: ratio, child: VideoPlayer(controller)),
                if (value.isBuffering)
                  const SizedBox.square(
                    dimension: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TvPanel extends StatelessWidget {
  const _TvPanel({
    required this.focused,
    required this.player,
    required this.showVideo,
  });

  final Channel focused;
  final LivePlayer player;
  final bool showVideo;

  @override
  Widget build(BuildContext context) {
    final playing = player.channel;
    final showsPlaying = playing != null && playing.kind == ChannelKind.tv;
    Widget screen;
    if (!showVideo) {
      screen = const ColoredBox(color: Colors.black);
    } else if (showsPlaying &&
        player.status == PlaybackStatus.playing &&
        player.controller != null) {
      screen = Stack(
        fit: StackFit.expand,
        children: [
          VideoSurface(controller: player.controller!),
          const Positioned(left: 10, top: 10, child: LivePill()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.black87],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Text(
                playing.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    } else if (showsPlaying && player.status == PlaybackStatus.connecting) {
      screen = ChannelPoster(
        channel: playing,
        overlay: Text(
          strings.connecting,
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
      );
    } else if (showsPlaying && player.status == PlaybackStatus.error) {
      screen = ChannelPoster(
        channel: playing,
        overlay: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            errorText(player.error),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ),
      );
    } else {
      screen = ChannelPoster(channel: focused);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Palette.outline, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(1),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: KeyedSubtree(
                key: ValueKey(
                  '${showsPlaying ? playing.id : focused.id}'
                  '${player.status.name}',
                ),
                child: screen,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            ChannelBadge(channel: focused, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    focused.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    focused.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _StatusLine(channel: focused, player: player),
        const Spacer(),
        if (playing != null && playing.id != focused.id)
          Text(
            strings.nowPlaying(playing.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Palette.muted),
          ),
      ],
    );
  }
}

class _RadioPanel extends StatelessWidget {
  const _RadioPanel({required this.focused, required this.player});

  final Channel focused;
  final LivePlayer player;

  @override
  Widget build(BuildContext context) {
    final playing = player.channel;
    final active =
        playing?.id == focused.id && player.status == PlaybackStatus.playing;
    final color = Color(focused.color);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            Color.lerp(color, Palette.background, 0.72)!,
            Palette.surface.withValues(alpha: 0.6),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border.all(color: Palette.outline.withValues(alpha: 0.6)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        children: [
          RadioHalo(
            color: color,
            active: active,
            size: 176,
            child: ChannelBadge(channel: focused, size: 82),
          ),
          Text(
            focused.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            focused.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Palette.muted),
          ),
          const SizedBox(height: 14),
          EqualizerBars(
            color: active ? color : Palette.outline,
            bars: 28,
            width: 240,
            height: 26,
            active: active,
          ),
          const SizedBox(height: 14),
          _StatusLine(channel: focused, player: player, center: true),
          const Spacer(),
          if (playing != null && playing.id != focused.id)
            Text(
              strings.nowPlaying(playing.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Palette.muted),
            ),
        ],
      ),
    );
  }
}
