import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/lan_import/lan_import.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/player.dart';
import 'package:gizlet_live/src/ui/browser.dart';
import 'package:gizlet_live/src/ui/qr_import_overlay.dart';
import 'package:gizlet_live/src/ui/theme.dart';
import 'package:gizlet_live/src/ui/visuals.dart';

import 'memory_storage.dart';

class _PlayingTvPlayer extends LivePlayer {
  _PlayingTvPlayer(Channel initial) {
    channel = initial;
    status = PlaybackStatus.playing;
  }
}

void main() {
  testWidgets('handheld theme disables ink splash and focus/hover tints', (
    tester,
  ) async {
    final theme = liveTheme();
    expect(theme.splashFactory, NoSplash.splashFactory);
    expect(theme.focusColor, Colors.transparent);
    expect(theme.hoverColor, Colors.transparent);
    expect(theme.highlightColor, Colors.transparent);
  });

  testWidgets('FocusCard avoids InkWell and blurred BoxShadow when focused', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    var activated = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        home: Scaffold(
          body: FocusCard(
            focusNode: focusNode,
            autofocus: true,
            onActivate: () => activated = true,
            child: const Text('Channel 1'),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(HandheldFocusCard), findsOneWidget);

    for (final decorated in tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(FocusCard),
        matching: find.byType(DecoratedBox),
      ),
    )) {
      final decoration = decorated.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
      }
    }

    await tester.tap(find.text('Channel 1'));
    await tester.pump();
    expect(activated, isTrue);
  });

  testWidgets('ChannelBadge renders without blur shadows', (tester) async {
    const channel = Channel(
      id: 'test-tv',
      name: 'Test TV',
      kind: ChannelKind.tv,
      url: 'https://example.com/live.m3u8',
      color: 0xFF38BDF8,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        home: const Scaffold(body: ChannelBadge(channel: channel, size: 40)),
      ),
    );

    for (final container in tester.widgetList<Container>(
      find.descendant(
        of: find.byType(ChannelBadge),
        matching: find.byType(Container),
      ),
    )) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
      }
    }
  });

  testWidgets(
    'EqualizerBars and RadioHalo isolate repaints via RepaintBoundary',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: liveTheme(),
          home: const Scaffold(
            body: Column(
              children: [
                EqualizerBars(active: true),
                RadioHalo(
                  color: Palette.accent,
                  active: true,
                  size: 80,
                  child: SizedBox.square(dimension: 24),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(EqualizerBars),
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.descendant(
          of: find.byType(RadioHalo),
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );
    },
  );

  testWidgets(
    'ChannelBrowser preview avoids ClipRRect saveLayer and blur shadows',
    (tester) async {
      final library = ChannelLibrary(MemoryStorage());
      await library.load();
      final tv = library.channels(ChannelKind.tv).first;
      final player = _PlayingTvPlayer(tv);
      addTearDown(player.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: liveTheme(),
          home: Scaffold(
            body: ChannelBrowser(
              kind: ChannelKind.tv,
              library: library,
              player: player,
              onFullscreen: () {},
              onToast: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(ClipRRect), findsNothing);
      expect(find.byType(InkWell), findsNothing);
    },
  );

  testWidgets(
    'QrCodeView and QrImportOverlay follow handheld Mali-G31 UI constraints',
    (tester) async {
      final library = ChannelLibrary(MemoryStorage());
      final session = _StaticLanSession();
      addTearDown(() async {
        await session.close();
        library.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: liveTheme(),
          home: Scaffold(
            body: SizedBox(
              width: 640,
              height: 404,
              child: QrImportOverlay(
                library: library,
                onClose: () {},
                onToast: (_) {},
                starter: (lib, {bool zh = false}) async => session,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(QrCodeView),
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(find.byType(ClipRRect), findsNothing);
      expect(find.byType(InkWell), findsNothing);

      for (final container in tester.widgetList<Container>(
        find.descendant(
          of: find.byType(QrImportOverlay),
          matching: find.byType(Container),
        ),
      )) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
        }
      }
    },
  );
}

class _StaticLanSession extends LanImportSession {
  final _events = StreamController<LanImportEvent>.broadcast();

  @override
  int get port => 54321;

  @override
  String get token => 'k7m2p9x4';

  @override
  List<LanAddress> get addresses => const [
    LanAddress(interfaceName: 'wlan0', address: '192.168.1.42'),
  ];

  @override
  Stream<LanImportEvent> get events => _events.stream;

  @override
  Future<void> close() async {
    if (!_events.isClosed) await _events.close();
  }
}
