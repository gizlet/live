import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('globalThis.gizletInput')
external JSObject? get _gizletInput;

String? gizletLanguage() => null;

bool isGizletDevice() => false;

bool hasGizletInput() => _gizletInput != null;

bool isBrowserKeyboardGamepad() {
  if (_gizletInput == null) return false;
  final pads = web.window.navigator.getGamepads().toDart;
  for (final pad in pads) {
    if (pad != null && pad.connected && pad.mapping == 'standard') {
      return false;
    }
  }
  return true;
}
