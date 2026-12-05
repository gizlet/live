import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

import 'environment.dart';
import 'library.dart';
import 'player.dart';
import 'storage/storage.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

/// Logical size of the Gizlet handheld screen. Larger windows scale it up.
const screenSize = Size(640, 480);

class GizletLiveApp extends StatefulWidget {
  const GizletLiveApp({super.key, this.storage, this.input});

  final KeyValueStorage? storage;
  final GizletInput? input;

  @override
  State<GizletLiveApp> createState() => _GizletLiveAppState();
}

class _GizletLiveAppState extends State<GizletLiveApp> {
  late final library = ChannelLibrary(
    widget.storage ?? KeyValueStorage.create(),
  );
  late final Future<void> loadLibrary;
  late final GizletInput input =
      widget.input ??
      (hasGizletInput()
          ? GizletInput.instance
          : GizletInput(const Stream.empty()));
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
      shortcuts: const <ShortcutActivator, Intent>{},
      home: GizletInputScope(
        input: input,
        child: Scaffold(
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
      ),
    );
  }
}
