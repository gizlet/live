import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'package:gizlet_live/src/app.dart';
import 'package:gizlet_live/src/channel.dart';
import 'package:gizlet_live/src/environment.dart';
import 'package:gizlet_live/src/lan_import/lan_import.dart';
import 'package:gizlet_live/src/library.dart';
import 'package:gizlet_live/src/player.dart';
import 'package:gizlet_live/src/presets.dart';
import 'package:gizlet_live/src/ui/add_page.dart';
import 'package:gizlet_live/src/ui/browser.dart';
import 'package:gizlet_live/src/ui/fullscreen.dart';
import 'package:gizlet_live/src/ui/keyboard.dart';
import 'package:gizlet_live/src/ui/qr_import_overlay.dart';
import 'package:gizlet_live/src/ui/shell.dart';
import 'package:gizlet_live/src/ui/strings.dart';
import 'package:gizlet_live/src/ui/theme.dart';

import 'memory_storage.dart';

Future<void> tapButton(
  WidgetTester tester,
  StreamController<GizletInputState> states,
  GizletButton button, {
  bool tapOnly = false,
}) async {
  if (tapOnly) {
    states.add(GizletInputState(presses: button.bit));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return;
  }
  states.add(GizletInputState(buttons: button.bit, presses: button.bit));
  await tester.pump();
  states.add(const GizletInputState());
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> type(WidgetTester tester, String text) async {
  for (final char in text.split('')) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA, character: char);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
  }
  await tester.pump();
}

class _FakePlayer extends LivePlayer {
  _FakePlayer(Channel initial) {
    channel = initial;
    status = PlaybackStatus.playing;
  }

  int stopCalls = 0;

  @override
  Future<void> stop() async {
    stopCalls++;
    channel = null;
    status = PlaybackStatus.idle;
    notifyListeners();
  }
}

void main() {
  testWidgets('browses with GizletInputScope and adds a channel', (
    tester,
  ) async {
    final storage = MemoryStorage();
    final states = StreamController<GizletInputState>();
    addTearDown(states.close);

    await tester.pumpWidget(
      GizletLiveApp(storage: storage, input: GizletInput(states.stream)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Gizlet Live'), findsOneWidget);
    expect(find.text(presetChannels.first.name), findsWidgets);

    await tapButton(tester, states, GizletButton.up);
    await tapButton(tester, states, GizletButton.right);
    expect(find.text('RTHK Radio 1'), findsWidgets);

    await tapButton(tester, states, GizletButton.right);
    await tapButton(tester, states, GizletButton.down);
    await tapButton(tester, states, GizletButton.down);
    await tapButton(tester, states, GizletButton.a);
    expect(find.byType(OnScreenKeyboard), findsOneWidget);

    // Use Gizlet D-pad + A on the on-screen keyboard to insert "https://".
    await tapButton(tester, states, GizletButton.up);
    await tapButton(tester, states, GizletButton.up);
    await tapButton(tester, states, GizletButton.a);

    // Physical keyboard typing and backspace work; Escape/Tab do not close it.
    await type(tester, 'example.com/live.m3u8x');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byType(OnScreenKeyboard), findsOneWidget);

    await tapButton(tester, states, GizletButton.b);
    expect(find.byType(OnScreenKeyboard), findsNothing);
    expect(find.text('https://example.com/live.m3u8'), findsOneWidget);

    // Enter finishes direct keyboard entry in the name field.
    await tapButton(tester, states, GizletButton.up);
    await tapButton(tester, states, GizletButton.a);
    expect(find.byType(OnScreenKeyboard), findsOneWidget);
    await type(tester, 'Test TV');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(OnScreenKeyboard), findsNothing);
    expect(find.text('Test TV'), findsOneWidget);

    await tapButton(tester, states, GizletButton.down);
    await tapButton(tester, states, GizletButton.down);
    await tapButton(tester, states, GizletButton.down);
    await tapButton(tester, states, GizletButton.a, tapOnly: true);

    expect(storage.values['library'], contains('example.com/live.m3u8'));
    expect(find.text('Test TV'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('ignores reserved keys Escape and Tab and raw shortcuts', (
    tester,
  ) async {
    final storage = MemoryStorage();
    final states = StreamController<GizletInputState>();
    addTearDown(states.close);

    await tester.pumpWidget(
      GizletLiveApp(storage: storage, input: GizletInput(states.stream)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final initialFocus = FocusManager.instance.primaryFocus;
    expect(initialFocus?.debugLabel, presetChannels.first.id);

    for (final key in [
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        FocusManager.instance.primaryFocus,
        same(initialFocus),
        reason: '$key must not act as a Gizlet button',
      );
    }

    await tapButton(tester, states, GizletButton.b);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab tv');
  });

  testWidgets('B stops active playback before moving focus to the tabs', (
    tester,
  ) async {
    final storage = MemoryStorage();
    final library = ChannelLibrary(storage);
    await library.load();
    final player = _FakePlayer(presetChannels.first);
    final states = StreamController<GizletInputState>();
    addTearDown(() {
      states.close();
      player.dispose();
      library.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        shortcuts: const <ShortcutActivator, Intent>{},
        home: GizletInputScope(
          input: GizletInput(states.stream),
          child: Scaffold(
            body: FittedBox(
              child: SizedBox(
                width: 720,
                height: 480,
                child: LiveShell(library: library, player: player),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      presetChannels.first.id,
    );

    await tapButton(tester, states, GizletButton.b);
    expect(player.stopCalls, 1);
    expect(player.isActive, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      presetChannels.first.id,
    );

    await tapButton(tester, states, GizletButton.b);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab tv');
  });

  testWidgets('leaves fullscreen when playback stops from outside', (
    tester,
  ) async {
    final storage = MemoryStorage();
    final library = ChannelLibrary(storage);
    await library.load();
    final player = _FakePlayer(presetChannels.first);
    final states = StreamController<GizletInputState>();
    addTearDown(() {
      states.close();
      player.dispose();
      library.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        shortcuts: const <ShortcutActivator, Intent>{},
        home: GizletInputScope(
          input: GizletInput(states.stream),
          child: Scaffold(
            body: FittedBox(
              child: SizedBox(
                width: 720,
                height: 480,
                child: LiveShell(library: library, player: player),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tapButton(tester, states, GizletButton.a);
    expect(find.byType(FullscreenView), findsOneWidget);

    // A pause from Gizlet OS (LiveMediaSession) stops the player.
    await player.stop();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(FullscreenView), findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      presetChannels.first.id,
    );

    // The D-pad moves through the list again rather than tuning channel 0.
    await tapButton(tester, states, GizletButton.down);
    expect(player.channel, isNull);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      isNot(presetChannels.first.id),
    );
  });

  testWidgets('FullscreenView handles GizletButtonIntent and ignores Escape', (
    tester,
  ) async {
    final tvChannels = presetChannels
        .where((channel) => channel.kind == ChannelKind.tv)
        .toList();
    final player = _FakePlayer(tvChannels[1]);
    final states = StreamController<GizletInputState>();
    final played = <Channel>[];
    var exited = false;
    addTearDown(() {
      states.close();
      player.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        shortcuts: const <ShortcutActivator, Intent>{},
        home: GizletInputScope(
          input: GizletInput(states.stream),
          child: Scaffold(
            body: SizedBox.fromSize(
              size: screenSize,
              child: FullscreenView(
                player: player,
                channels: tvChannels,
                onPlay: (channel) {
                  played.add(channel);
                  player.channel = channel;
                },
                onExit: () => exited = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tapButton(tester, states, GizletButton.down);
    expect(played.last.id, tvChannels[2].id);

    await tapButton(tester, states, GizletButton.up);
    expect(played.last.id, tvChannels[1].id);

    await tapButton(tester, states, GizletButton.left);
    expect(played.last.id, tvChannels[0].id);

    await tapButton(tester, states, GizletButton.right);
    expect(played.last.id, tvChannels[1].id);

    expect(find.byType(LivePill), findsOneWidget);
    await tapButton(tester, states, GizletButton.a);
    expect(find.byType(LivePill), findsNothing);
    await tapButton(tester, states, GizletButton.a);
    expect(find.byType(LivePill), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 100));
    expect(exited, isFalse);

    await tapButton(tester, states, GizletButton.b);
    expect(exited, isTrue);

    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('receives gizlet/input EventChannel messages end-to-end', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MockStreamHandlerEventSink? sink;
    messenger.setMockStreamHandler(
      GizletInput.channel,
      MockStreamHandler.inline(
        onListen: (_, events) {
          sink = events;
        },
        onCancel: (_) {
          sink = null;
        },
      ),
    );
    addTearDown(
      () => messenger.setMockStreamHandler(GizletInput.channel, null),
    );

    final input = GizletInput(
      GizletInput.channel.receiveBroadcastStream().map(
        GizletInputState.fromMessage,
      ),
    );
    await tester.pumpWidget(
      GizletLiveApp(storage: MemoryStorage(), input: input),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(sink, isNotNull);
    sink!.success({
      'buttons': GizletButton.up.bit,
      'presses': GizletButton.up.bit,
      'sticks': [0.0, 0.0, 0.0, 0.0],
      'raw': [0.0, 0.0, 0.0, 0.0],
      'triggers': [0.0, 0.0],
      'active': true,
    });
    await tester.pump();
    sink!.success({'buttons': 0, 'presses': 0});
    await tester.pump(const Duration(milliseconds: 300));

    sink!.success({
      'buttons': GizletButton.right.bit,
      'presses': GizletButton.right.bit,
    });
    await tester.pump();
    sink!.success({'buttons': 0, 'presses': 0});
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('RTHK Radio 1'), findsWidgets);
  });

  testWidgets(
    'default desktop path uses default keys and ignores reserved keys',
    (tester) async {
      Future<void> pressKey(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      final storage = MemoryStorage();
      await tester.pumpWidget(GizletLiveApp(storage: storage));
      await tester.pump(const Duration(milliseconds: 300));

      final initialFocus = FocusManager.instance.primaryFocus;
      expect(initialFocus?.debugLabel, presetChannels.first.id);

      // Reserved keys and modified combos do nothing on the default desktop path.
      await pressKey(LogicalKeyboardKey.escape);
      await pressKey(LogicalKeyboardKey.tab);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await pressKey(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await pressKey(LogicalKeyboardKey.keyJ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await pressKey(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(FocusManager.instance.primaryFocus, same(initialFocus));

      // Default D-pad (Arrows / WASD), A (Space / Enter / K), and B (Backspace / J).
      await pressKey(LogicalKeyboardKey.arrowUp);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab tv');

      await pressKey(LogicalKeyboardKey.keyD);
      expect(find.text('RTHK Radio 1'), findsWidgets);

      await pressKey(LogicalKeyboardKey.arrowRight);
      await pressKey(LogicalKeyboardKey.keyS);
      await pressKey(LogicalKeyboardKey.arrowDown);
      await pressKey(LogicalKeyboardKey.keyK);
      expect(find.byType(OnScreenKeyboard), findsOneWidget);

      // On the desktop path without a gamepad, the keyboard stays a virtual
      // gamepad even while OnScreenKeyboard is open (WASD/Arrows move, K/Space/
      // Enter press the selected key, J/Backspace act as B to close).
      await pressKey(LogicalKeyboardKey.arrowUp);
      await pressKey(LogicalKeyboardKey.keyW);
      await pressKey(LogicalKeyboardKey.keyK); // "https://"
      await pressKey(LogicalKeyboardKey.keyS);
      await pressKey(LogicalKeyboardKey.keyS);
      await pressKey(LogicalKeyboardKey.keyA);
      await pressKey(LogicalKeyboardKey.space); // "q"
      await pressKey(LogicalKeyboardKey.keyW);
      await pressKey(LogicalKeyboardKey.keyW);
      await pressKey(LogicalKeyboardKey.keyD);
      await pressKey(LogicalKeyboardKey.keyD);
      await pressKey(LogicalKeyboardKey.keyD);
      await pressKey(LogicalKeyboardKey.enter); // ".com"
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.byType(OnScreenKeyboard), findsOneWidget);

      await pressKey(LogicalKeyboardKey.keyJ);
      expect(find.byType(OnScreenKeyboard), findsNothing);
      expect(find.text('https://q.com'), findsOneWidget);

      await pressKey(LogicalKeyboardKey.keyS);
      await pressKey(LogicalKeyboardKey.keyS);
      await pressKey(LogicalKeyboardKey.space);

      expect(storage.values['library'], contains('https://q.com'));
      expect(find.text('q.com'), findsWidgets);

      // B via J and Backspace returns focus to the tabs.
      await pressKey(LogicalKeyboardKey.keyJ);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab tv');
      await pressKey(LogicalKeyboardKey.arrowDown);
      await pressKey(LogicalKeyboardKey.backspace);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab tv');

      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'browser virtual-gamepad host suppresses direct typing on OnScreenKeyboard',
    (tester) async {
      debugBrowserKeyboardGamepad = () => true;
      addTearDown(() => debugBrowserKeyboardGamepad = null);

      final storage = MemoryStorage();
      final states = StreamController<GizletInputState>();
      addTearDown(states.close);

      await tester.pumpWidget(
        GizletLiveApp(storage: storage, input: GizletInput(states.stream)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tapButton(tester, states, GizletButton.up);
      await tapButton(tester, states, GizletButton.right);
      await tapButton(tester, states, GizletButton.right);
      await tapButton(tester, states, GizletButton.down);
      await tapButton(tester, states, GizletButton.down);
      await tapButton(tester, states, GizletButton.a);
      expect(find.byType(OnScreenKeyboard), findsOneWidget);

      // Mapped keys and direct characters must not type or close via _onTextKey
      // while the browser gizlet-input host owns the keyboard as a gamepad.
      await type(tester, 'abc');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyJ, character: 'j');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyJ);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK, character: 'k');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.byType(OnScreenKeyboard), findsOneWidget);
      expect(find.text('abc'), findsNothing);

      // GizletButtonIntent from the browser host still drives the keyboard.
      await tapButton(tester, states, GizletButton.up);
      await tapButton(tester, states, GizletButton.up);
      await tapButton(tester, states, GizletButton.a);
      expect(find.text('https://'), findsWidgets);

      // Once a standard gamepad connects in the browser, direct typing resumes.
      debugBrowserKeyboardGamepad = () => false;
      await type(tester, 'ok.com');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(OnScreenKeyboard), findsNothing);
      expect(find.text('https://ok.com'), findsOneWidget);
    },
  );

  testWidgets('imports M3U to radio with D-pad and moves existing TV entries', (
    tester,
  ) async {
    final storage = MemoryStorage()
      ..playlist =
          '#EXTM3U\n'
          '#EXTINF:-1 ,BCC中广流行\n'
          'http://stream.rcs.revma.com/aw9uqyxy2tzuv\n'
          '#EXTINF:-1 ,China Plus Radio\n'
          'https://sk.cri.cn/am846.m3u8\n';
    final states = StreamController<GizletInputState>();
    addTearDown(states.close);

    await tester.pumpWidget(
      GizletLiveApp(storage: storage, input: GizletInput(states.stream)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Switch to the Add tab and move right to the import buttons.
    await tapButton(tester, states, GizletButton.up);
    await tapButton(tester, states, GizletButton.right);
    await tapButton(tester, states, GizletButton.right);
    await tapButton(tester, states, GizletButton.down);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'name');

    await tapButton(tester, states, GizletButton.right);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'scan qr');
    await tapButton(tester, states, GizletButton.down);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'import tv');

    // First import to TV by mistake, then move down and import to Radio.
    await tapButton(tester, states, GizletButton.a);
    expect(storage.values['library'], contains('"kind":"tv"'));

    await tapButton(tester, states, GizletButton.down);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'import radio');
    await tapButton(tester, states, GizletButton.a);
    expect(storage.values['library'], contains('"kind":"radio"'));
    expect(storage.values['library'], isNot(contains('"kind":"tv"')));

    // Up from import radio returns to import tv, then scan qr; left returns to
    // the form, and pressing Up reaches the top tabs without getting stuck.
    await tapButton(tester, states, GizletButton.up);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'import tv');
    await tapButton(tester, states, GizletButton.left);
    expect(FocusManager.instance.primaryFocus?.debugLabel, isNot('import tv'));

    // Pressing Up from scan qr reaches the top tabs without getting stuck.
    await tapButton(tester, states, GizletButton.right);
    for (var i = 0; i < 4; i++) {
      if (FocusManager.instance.primaryFocus?.debugLabel == 'tab add') break;
      await tapButton(tester, states, GizletButton.up);
    }
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tab add');

    // Go to the Radio tab and verify both stations appear there.
    await tapButton(tester, states, GizletButton.left);
    expect(find.text('BCC中广流行'), findsWidgets);
    expect(find.text('China Plus Radio'), findsWidgets);

    // Switch to the TV tab and verify neither station remains there.
    await tapButton(tester, states, GizletButton.left);
    expect(find.text('BCC中广流行'), findsNothing);
    expect(find.text('China Plus Radio'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('stopping playback when a playing channel is reclassified', (
    tester,
  ) async {
    final storage = MemoryStorage()
      ..playlist = '#EXTM3U\n#EXTINF:-1,CNR\nhttps://example.com/cnr.m3u8\n';
    final library = ChannelLibrary(storage);
    await library.importPlaylist(fallback: ChannelKind.tv);
    final tvChannel = library.channels(ChannelKind.tv).first;
    final player = _FakePlayer(tvChannel);
    final states = StreamController<GizletInputState>();
    addTearDown(() {
      states.close();
      player.dispose();
      library.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        shortcuts: const <ShortcutActivator, Intent>{},
        home: GizletInputScope(
          input: GizletInput(states.stream),
          child: Scaffold(
            body: FittedBox(
              child: SizedBox(
                width: 720,
                height: 480,
                child: LiveShell(library: library, player: player),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(player.isActive, isTrue);
    await library.importPlaylist(fallback: ChannelKind.radio);
    await tester.pump();
    expect(player.stopCalls, 1);
    expect(player.isActive, isFalse);
  });

  test('ImportSummary localized messages cover added and moved outcomes', () {
    const zh = Strings(true);
    const en = Strings(false);

    expect(zh.importResult(const ImportSummary()), zh.importNothing);
    expect(
      zh.importResult(const ImportSummary(addedRadio: 426)),
      '已导入 426 个电台频道',
    );
    expect(
      zh.importResult(const ImportSummary(movedToRadio: 12)),
      '已将 12 个频道移至电台',
    );
    expect(
      en.importResult(const ImportSummary(addedTv: 1)),
      'Imported 1 TV channel',
    );
    expect(
      en.importResult(const ImportSummary(addedTv: 2, addedRadio: 3)),
      'Imported 2 TV, 3 radio',
    );
    expect(en.importResult(const ImportSummary(movedToTv: 4)), 'Moved 4 to TV');
  });

  testWidgets('AddPage fits 640x480 with a long import path', (tester) async {
    final storage = _LongPathStorage();
    final library = ChannelLibrary(storage);
    addTearDown(library.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        home: Scaffold(
          body: SizedBox(
            width: screenSize.width,
            height: screenSize.height - 48 - 28,
            child: AddPage(library: library, onToast: (_) {}, onAdded: (_) {}),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(strings.qrOpenButton), findsOneWidget);
    expect(find.text(strings.importTvButton), findsOneWidget);
    expect(find.text(strings.importRadioButton), findsOneWidget);
  });

  testWidgets(
    'QrImportOverlay displays QR, switches NIC, receives events, and closes on B',
    (tester) async {
      final storage = MemoryStorage();
      final library = ChannelLibrary(storage);
      final states = StreamController<GizletInputState>();
      final toasts = <String>[];
      final fakeSession = _FakeLanSession(
        addresses: const [
          LanAddress(interfaceName: 'wlan0', address: '192.168.1.42'),
          LanAddress(interfaceName: 'eth0', address: '192.168.50.18'),
        ],
      );
      addTearDown(() async {
        await states.close();
        await fakeSession.close();
        library.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: liveTheme(),
          shortcuts: const <ShortcutActivator, Intent>{},
          home: GizletInputScope(
            input: GizletInput(states.stream),
            child: Scaffold(
              body: SizedBox(
                width: screenSize.width,
                height: screenSize.height - 48 - 28,
                child: AddPage(
                  library: library,
                  onToast: toasts.add,
                  onAdded: (_) {},
                  lanImportStarter: (lib, {bool zh = false}) async =>
                      fakeSession,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Open QR overlay by tapping the QR button.
      await tester.tap(find.text(strings.qrOpenButton));
      await tester.pumpAndSettle();

      expect(find.byType(QrImportOverlay), findsOneWidget);
      expect(find.byType(QrCodeView), findsOneWidget);
      expect(find.text('http://192.168.1.42:54321/s/testtok1'), findsOneWidget);

      // Default focus is on Done; Left twice moves to Switch IP and A cycles NIC.
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'qr done');
      await tapButton(tester, states, GizletButton.left);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'qr refresh');
      await tapButton(tester, states, GizletButton.left);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'qr switch ip');
      await tapButton(tester, states, GizletButton.a);
      expect(
        find.text('http://192.168.50.18:54321/s/testtok1'),
        findsOneWidget,
      );

      // Up/Down stay trapped inside the overlay.
      await tapButton(tester, states, GizletButton.up);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'qr switch ip');

      // Incoming phone import event updates live log and emits toast.
      final added = Channel.custom(
        name: 'Phone TV',
        url: 'https://example.com/phone.m3u8',
        kind: ChannelKind.tv,
      );
      fakeSession.controller.add(LanChannelAdded(added));
      await tester.pump();
      await tester.pump();
      expect(toasts.last, strings.added('Phone TV'));
      expect(find.text(strings.added('Phone TV')), findsOneWidget);

      // B closes the overlay, closes the server, and restores focus to scan qr.
      await tapButton(tester, states, GizletButton.b);
      expect(find.byType(QrImportOverlay), findsNothing);
      expect(fakeSession.closed, isTrue);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'scan qr');
    },
  );

  testWidgets('QrImportOverlay shows offline notice and retries cleanly', (
    tester,
  ) async {
    final library = ChannelLibrary(MemoryStorage());
    final states = StreamController<GizletInputState>();
    var attempts = 0;
    final offline = _FakeLanSession(addresses: const []);
    final online = _FakeLanSession(
      addresses: const [
        LanAddress(interfaceName: 'wlan0', address: '192.168.1.55'),
      ],
    );
    addTearDown(() async {
      await states.close();
      await offline.close();
      await online.close();
      library.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: liveTheme(),
        shortcuts: const <ShortcutActivator, Intent>{},
        home: GizletInputScope(
          input: GizletInput(states.stream),
          child: Scaffold(
            body: SizedBox(
              width: screenSize.width,
              height: screenSize.height - 48 - 28,
              child: QrImportOverlay(
                library: library,
                onClose: () {},
                onToast: (_) {},
                starter: (lib, {bool zh = false}) async {
                  attempts++;
                  return attempts == 1 ? offline : online;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(strings.qrNoNetworkTitle), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'qr refresh');

    await tapButton(tester, states, GizletButton.a);
    await tester.pump();
    expect(attempts, 2);
    expect(offline.closed, isTrue);
    expect(find.byType(QrCodeView), findsOneWidget);
    expect(find.text('http://192.168.1.55:54321/s/testtok1'), findsOneWidget);
  });
}

class _LongPathStorage extends MemoryStorage {
  @override
  String? get importPath =>
      '/Users/administrator/Library/Application Support/io.gizlet.live/channels.m3u';
}

class _FakeLanSession extends LanImportSession {
  _FakeLanSession({required this.addresses});

  final controller = StreamController<LanImportEvent>.broadcast();
  bool closed = false;

  @override
  int get port => 54321;

  @override
  String get token => 'testtok1';

  @override
  final List<LanAddress> addresses;

  @override
  Stream<LanImportEvent> get events => controller.stream;

  @override
  Future<void> close() async {
    closed = true;
    if (!controller.isClosed) await controller.close();
  }
}
