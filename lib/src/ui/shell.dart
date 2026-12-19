import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

import '../channel.dart';
import '../library.dart';
import '../player.dart';
import 'add_page.dart';
import 'browser.dart';
import 'fullscreen.dart';
import 'strings.dart';
import 'theme.dart';
import 'visuals.dart';

enum Section { tv, radio, add }

class LiveShell extends StatefulWidget {
  const LiveShell({super.key, required this.library, required this.player});

  final ChannelLibrary library;
  final LivePlayer player;

  @override
  State<LiveShell> createState() => _LiveShellState();
}

class _LiveShellState extends State<LiveShell> {
  Section section = Section.tv;
  bool fullscreen = false;
  final tabNodes = [
    for (final section in Section.values)
      FocusNode(debugLabel: 'tab ${section.name}'),
  ];
  final bodyScope = FocusScopeNode(debugLabel: 'body');
  String? toast;
  Timer? toastTimer;

  LivePlayer get player => widget.player;
  ChannelLibrary get library => widget.library;

  @override
  void initState() {
    super.initState();
    player.addListener(_onPlayerChanged);
    library.addListener(_onLibraryChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => focusBody());
  }

  @override
  void didUpdateWidget(LiveShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_onPlayerChanged);
      widget.player.addListener(_onPlayerChanged);
    }
    if (oldWidget.library != widget.library) {
      oldWidget.library.removeListener(_onLibraryChanged);
      widget.library.addListener(_onLibraryChanged);
    }
  }

  @override
  void dispose() {
    player.removeListener(_onPlayerChanged);
    library.removeListener(_onLibraryChanged);
    toastTimer?.cancel();
    for (final node in tabNodes) {
      node.dispose();
    }
    bodyScope.dispose();
    super.dispose();
  }

  void showToast(String message) {
    toastTimer?.cancel();
    setState(() => toast = message);
    toastTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => toast = null);
    });
  }

  void focusBody() {
    if (!mounted) return;
    final remembered = bodyScope.focusedChild;
    if (remembered != null &&
        remembered != bodyScope &&
        remembered.context != null &&
        remembered.canRequestFocus) {
      remembered.requestFocus();
      return;
    }
    final candidates = bodyScope.traversalDescendants
        .where((node) => node.canRequestFocus && node.context != null)
        .toList();
    if (candidates.isEmpty) {
      tabNodes[section.index].requestFocus();
      return;
    }
    candidates.sort((a, b) {
      final dy = a.rect.top - b.rect.top;
      if (dy.abs() > 4) return dy < 0 ? -1 : 1;
      return a.rect.left.compareTo(b.rect.left);
    });
    candidates.first.requestFocus();
  }

  void selectSection(Section next) {
    if (section == next) return;
    setState(() => section = next);
  }

  void enterFullscreen() {
    if (player.channel?.kind != ChannelKind.tv) return;
    setState(() => fullscreen = true);
  }

  void exitFullscreen() {
    setState(() => fullscreen = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => focusBody());
  }

  /// Fullscreen shows the channel that plays. When playback stops from
  /// outside the fullscreen view (a pause from Gizlet OS, for example), go
  /// back to the list instead of showing an empty screen.
  void _onPlayerChanged() {
    if (fullscreen && mounted && player.channel == null) exitFullscreen();
  }

  void _onLibraryChanged() {
    final playing = player.channel;
    if (playing == null) return;
    final updated = library.byId(playing.id);
    if (updated == null || updated.kind != playing.kind) {
      unawaited(player.stop());
    }
  }

  void onChannelAdded(Channel channel) {
    showToast(strings.added(channel.name));
    setState(
      () =>
          section = channel.kind == ChannelKind.tv ? Section.tv : Section.radio,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => focusBody());
  }

  Object? _onBodyButton(GizletButtonIntent intent) {
    if (intent.button == GizletButton.up) {
      final current = FocusManager.instance.primaryFocus;
      if (current == null) return null;
      final top = current.rect.top;
      final hasAbove = bodyScope.traversalDescendants.any(
        (other) =>
            other != current &&
            other.canRequestFocus &&
            other.rect.bottom <= top + 1,
      );
      if (hasAbove) return null;
      tabNodes[section.index].requestFocus();
      return true;
    }
    if (intent.button == GizletButton.b) {
      if (section != Section.add && player.isActive) {
        player.stop();
      } else {
        tabNodes[section.index].requestFocus();
      }
      return true;
    }
    return null;
  }

  Object? _onTopButton(GizletButtonIntent intent) {
    switch (intent.button) {
      case GizletButton.down:
        focusBody();
        return true;
      case GizletButton.up:
        return true;
      case GizletButton.left:
      case GizletButton.right:
        final step = intent.button == GizletButton.left ? -1 : 1;
        final focused = tabNodes.indexWhere((tab) => tab.hasPrimaryFocus);
        final next = ((focused < 0 ? section.index : focused) + step).clamp(
          0,
          tabNodes.length - 1,
        );
        tabNodes[next].requestFocus();
        return true;
      case GizletButton.b:
        if (section != Section.add && player.isActive) {
          player.stop();
          return true;
        }
        return null;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([library, player]),
      builder: (context, _) => Stack(
        children: [
          Visibility(
            visible: !fullscreen,
            maintainState: true,
            child: Stack(
              children: [
                Positioned.fill(child: _Backdrop(section: section)),
                Column(
                  children: [
                    Actions(
                      actions: {
                        GizletButtonIntent: CallbackAction<GizletButtonIntent>(
                          onInvoke: _onTopButton,
                        ),
                      },
                      child: FocusTraversalGroup(child: _topBar()),
                    ),
                    Expanded(
                      child: Actions(
                        actions: {
                          GizletButtonIntent:
                              CallbackAction<GizletButtonIntent>(
                                onInvoke: _onBodyButton,
                              ),
                        },
                        child: FocusScope(
                          node: bodyScope,
                          child: KeyedSubtree(
                            key: ValueKey(section),
                            child: _body(),
                          ),
                        ),
                      ),
                    ),
                    _hintBar(),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 40,
                  child: IgnorePointer(
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: toast == null
                            ? const SizedBox.shrink()
                            : _Toast(key: ValueKey(toast), message: toast!),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (fullscreen)
            Positioned.fill(
              child: FullscreenView(
                player: player,
                channels: library.channels(ChannelKind.tv),
                onPlay: (channel) {
                  player.play(channel);
                  library.markPlayed(channel);
                },
                onExit: exitFullscreen,
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    switch (section) {
      case Section.tv:
      case Section.radio:
        return ChannelBrowser(
          kind: section == Section.tv ? ChannelKind.tv : ChannelKind.radio,
          library: library,
          player: player,
          onFullscreen: enterFullscreen,
          onToast: showToast,
          showVideo: !fullscreen,
        );
      case Section.add:
        return AddPage(
          library: library,
          onToast: showToast,
          onAdded: onChannelAdded,
        );
    }
  }

  Widget _topBar() {
    final playing = player.channel;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: Palette.accentGradient,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.podcasts_rounded,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'Gizlet Live',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 18),
          for (final item in Section.values) ...[
            _TabChip(
              focusNode: tabNodes[item.index],
              icon: switch (item) {
                Section.tv => Icons.live_tv_rounded,
                Section.radio => Icons.radio_rounded,
                Section.add => Icons.add_circle_outline_rounded,
              },
              label: switch (item) {
                Section.tv => strings.tv,
                Section.radio => strings.radio,
                Section.add => strings.add,
              },
              selected: section == item,
              onFocus: () => selectSection(item),
              onActivate: () {
                selectSection(item);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => focusBody(),
                );
              },
            ),
            const SizedBox(width: 6),
          ],
          const Spacer(),
          if (playing != null)
            _NowPlayingChip(channel: playing, player: player),
          const SizedBox(width: 10),
          const _Clock(),
        ],
      ),
    );
  }

  Widget _hintBar() {
    final hints = <(String, String)>[];
    if (section == Section.add) {
      hints
        ..add(('A', strings.select))
        ..add(('B', strings.back));
    } else {
      hints
        ..add(('A', strings.play))
        ..add(('B', player.isActive ? strings.stop : strings.back));
    }
    hints.add(('', strings.move));
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Palette.outline, width: 0.5)),
      ),
      child: Row(
        children: [
          for (final (glyph, label) in hints) ...[
            ButtonGlyph(
              glyph,
              icon: glyph.isEmpty ? Icons.gamepad_rounded : null,
              color: switch (glyph) {
                'A' => Palette.success,
                'B' => Palette.live,
                _ => Palette.muted,
              },
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Palette.muted),
            ),
            const SizedBox(width: 14),
          ],
          const Spacer(),
          Text(
            strings.madeWith,
            style: TextStyle(
              fontSize: 10,
              color: Palette.muted.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.section});

  final Section section;

  @override
  Widget build(BuildContext context) {
    final tint = switch (section) {
      Section.tv => Palette.accent,
      Section.radio => Palette.accentAlt,
      Section.add => Palette.success,
    };
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.background,
          gradient: RadialGradient(
            center: const Alignment(-0.9, -1.1),
            radius: 1.3,
            colors: [tint.withValues(alpha: 0.18), Palette.background],
          ),
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onFocus,
    required this.onActivate,
  });

  final FocusNode focusNode;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onFocus;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return HandheldFocusCard(
      focusNode: focusNode,
      height: 30,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.transparent,
      focusColor: Palette.raised,
      borderColor: Colors.white,
      gradient: selected ? Palette.accentGradient : null,
      onActivate: onActivate,
      onFocus: (value) {
        if (value) onFocus();
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: selected ? Colors.white : Palette.muted),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _NowPlayingChip extends StatelessWidget {
  const _NowPlayingChip({required this.channel, required this.player});

  final Channel channel;
  final LivePlayer player;

  @override
  Widget build(BuildContext context) {
    final color = switch (player.status) {
      PlaybackStatus.error => Palette.live,
      PlaybackStatus.connecting => Palette.muted,
      _ => Palette.success,
    };
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Palette.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Palette.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (player.status == PlaybackStatus.error)
            const Icon(
              Icons.error_outline_rounded,
              size: 13,
              color: Palette.live,
            )
          else
            EqualizerBars(
              color: color,
              width: 12,
              height: 11,
              active: player.status == PlaybackStatus.playing,
            ),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              channel.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late Timer timer;
  DateTime now = DateTime.now();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String two(int value) => value.toString().padLeft(2, '0');
    return Text(
      '${two(now.hour)}:${two(now.minute)}',
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Palette.muted,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: Palette.raised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.accent, width: 1.5),
      ),
      child: Text(
        message,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
