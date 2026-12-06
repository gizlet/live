import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

import '../channel.dart';
import '../player.dart';
import 'browser.dart';
import 'strings.dart';
import 'theme.dart';

class FullscreenView extends StatefulWidget {
  const FullscreenView({
    super.key,
    required this.player,
    required this.channels,
    required this.onPlay,
    required this.onExit,
  });

  final LivePlayer player;
  final List<Channel> channels;
  final ValueChanged<Channel> onPlay;
  final VoidCallback onExit;

  @override
  State<FullscreenView> createState() => _FullscreenViewState();
}

class _FullscreenViewState extends State<FullscreenView> {
  final focusNode = FocusNode(debugLabel: 'fullscreen');
  bool overlay = true;
  Timer? hideTimer;

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_syncOverlay);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focusNode.requestFocus();
    });
    reveal();
  }

  @override
  void didUpdateWidget(FullscreenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_syncOverlay);
      oldWidget.player.setFullscreenOverlay(false);
      widget.player.addListener(_syncOverlay);
      _syncOverlay();
    }
  }

  @override
  void dispose() {
    hideTimer?.cancel();
    widget.player.removeListener(_syncOverlay);
    widget.player.setFullscreenOverlay(false);
    focusNode.dispose();
    super.dispose();
  }

  void _syncOverlay() {
    if (!mounted) return;
    final wantOverlay =
        !overlay &&
        widget.player.status == PlaybackStatus.playing &&
        widget.player.controller != null;
    widget.player.setFullscreenOverlay(wantOverlay);
  }

  void reveal() {
    hideTimer?.cancel();
    if (!overlay) setState(() => overlay = true);
    _syncOverlay();
    hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => overlay = false);
        _syncOverlay();
      }
    });
  }

  void step(int delta) {
    final channels = widget.channels;
    if (channels.isEmpty) return;
    final index = channels.indexWhere(
      (channel) => channel.id == widget.player.channel?.id,
    );
    final next = (index + delta) % channels.length;
    widget.onPlay(channels[next < 0 ? next + channels.length : next]);
    reveal();
  }

  Object? _onButton(GizletButtonIntent intent) {
    switch (intent.button) {
      case GizletButton.up:
      case GizletButton.left:
        step(-1);
      case GizletButton.down:
      case GizletButton.right:
        step(1);
      case GizletButton.b:
        widget.onExit();
      case GizletButton.a:
        if (overlay) {
          hideTimer?.cancel();
          setState(() => overlay = false);
          _syncOverlay();
        } else {
          reveal();
        }
      default:
        return true;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final channel = player.channel;
    final controller = player.controller;
    Widget content;
    if (channel == null) {
      content = const SizedBox.shrink();
    } else if (player.status == PlaybackStatus.playing && controller != null) {
      content = VideoSurface(controller: controller);
    } else {
      content = ChannelPoster(
        channel: channel,
        overlay: Text(
          player.status == PlaybackStatus.error
              ? errorText(player.error)
              : strings.connecting,
          style: const TextStyle(fontSize: 13, color: Colors.white70),
        ),
      );
    }
    final index = channel == null
        ? -1
        : widget.channels.indexWhere((item) => item.id == channel.id);

    return Actions(
      actions: {
        GizletButtonIntent: CallbackAction<GizletButtonIntent>(
          onInvoke: _onButton,
        ),
      },
      child: Focus(
        focusNode: focusNode,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: reveal,
          onDoubleTap: widget.onExit,
          child: ColoredBox(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                content,
                if (overlay)
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.black87, Colors.transparent],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: channel == null
                            ? null
                            : Row(
                                children: [
                                  ChannelBadge(channel: channel, size: 38),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          channel.name,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          channel.subtitle,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (player.status == PlaybackStatus.playing)
                                    const LivePill(),
                                  if (index >= 0) ...[
                                    const SizedBox(width: 10),
                                    Text(
                                      '${index + 1}/${widget.channels.length}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white70,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, Colors.black87],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: Row(
                          children: [
                            for (final (glyph, label, color) in [
                              ('', strings.switchChannel, Palette.muted),
                              ('A', strings.info, Palette.success),
                              ('B', strings.back, Palette.live),
                            ]) ...[
                              ButtonGlyph(
                                glyph,
                                color: color,
                                icon: glyph.isEmpty
                                    ? Icons.unfold_more_rounded
                                    : null,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(width: 14),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
