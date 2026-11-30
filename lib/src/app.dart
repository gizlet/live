import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'library.dart';
import 'player.dart';
import 'storage/storage.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

/// Logical size of the Gizlet handheld screen. Larger windows scale it up.
const screenSize = Size(640, 480);

/// The handheld runner sends arrow keys, Enter for A and Escape for B.
const liveShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
    TraversalDirection.up,
  ),
  SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
    TraversalDirection.down,
  ),
  SingleActivator(LogicalKeyboardKey.arrowLeft): DirectionalFocusIntent(
    TraversalDirection.left,
  ),
  SingleActivator(LogicalKeyboardKey.arrowRight): DirectionalFocusIntent(
    TraversalDirection.right,
  ),
  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
  SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.tab, shift: true): PreviousFocusIntent(),
};

class GizletLiveApp extends StatefulWidget {
  const GizletLiveApp({super.key, this.storage});

  final KeyValueStorage? storage;

  @override
  State<GizletLiveApp> createState() => _GizletLiveAppState();
}

class _GizletLiveAppState extends State<GizletLiveApp> {
  late final library = ChannelLibrary(
    widget.storage ?? KeyValueStorage.create(),
  );
  late final Future<void> loadLibrary;
  final player = LivePlayer();

  @override
  void initState() {
    super.initState();
    loadLibrary = library.load();
  }

  @override
  void dispose() {
    player.dispose();
    library.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gizlet Live',
      debugShowCheckedModeBanner: false,
      theme: liveTheme(),
      shortcuts: liveShortcuts,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(
          child: FittedBox(
            child: SizedBox.fromSize(
              size: screenSize,
              child: ClipRect(
                child: FutureBuilder<void>(
                  future: loadLibrary,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return LiveShell(library: library, player: player);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
