import 'dart:async';

import 'package:flutter/services.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

/// Desktop development fallback for `flutter run -d macos` (and desktop Linux
/// outside Gizlet OS), where neither flutter_gizlet's `gizlet/input` channel
/// nor the browser `gizlet-input` host is present.
///
/// Maps device-input's default D-pad, A and B keys to [GizletInputState] so
/// [GizletInputScope] drives the UI identically across handheld, web and
/// desktop. Reserved keys (Escape, Tab, F1–F12 and modifiers) are left to the
/// system, and keys pressed with Control, Alt or Meta are ignored. While
/// [setTextMode] is enabled, only arrow keys act as D-pad so typing works.
class DesktopGizletInput {
  DesktopGizletInput() {
    _active.add(this);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  static final Set<DesktopGizletInput> _active = {};
  static bool _textMode = false;

  static final _keys = <PhysicalKeyboardKey, GizletButton>{
    PhysicalKeyboardKey.arrowUp: GizletButton.up,
    PhysicalKeyboardKey.keyW: GizletButton.up,
    PhysicalKeyboardKey.arrowDown: GizletButton.down,
    PhysicalKeyboardKey.keyS: GizletButton.down,
    PhysicalKeyboardKey.arrowLeft: GizletButton.left,
    PhysicalKeyboardKey.keyA: GizletButton.left,
    PhysicalKeyboardKey.arrowRight: GizletButton.right,
    PhysicalKeyboardKey.keyD: GizletButton.right,
    PhysicalKeyboardKey.space: GizletButton.a,
    PhysicalKeyboardKey.enter: GizletButton.a,
    PhysicalKeyboardKey.numpadEnter: GizletButton.a,
    PhysicalKeyboardKey.keyK: GizletButton.a,
    PhysicalKeyboardKey.backspace: GizletButton.b,
    PhysicalKeyboardKey.keyJ: GizletButton.b,
  };

  static final _arrows = <PhysicalKeyboardKey>{
    PhysicalKeyboardKey.arrowUp,
    PhysicalKeyboardKey.arrowDown,
    PhysicalKeyboardKey.arrowLeft,
    PhysicalKeyboardKey.arrowRight,
  };

  final StreamController<GizletInputState> _controller =
      StreamController<GizletInputState>.broadcast();
  final Set<PhysicalKeyboardKey> _down = {};
  late final GizletInput input = GizletInput(_controller.stream);

  static void setTextMode(bool on) {
    if (_textMode == on) return;
    _textMode = on;
    for (final instance in _active) {
      instance._clear();
    }
  }

  int _buttonsBitmask() {
    var bits = 0;
    for (final key in _down) {
      final button = _keys[key];
      if (button != null) bits |= button.bit;
    }
    return bits;
  }

  void _clear() {
    if (_down.isEmpty) return;
    _down.clear();
    if (!_controller.isClosed) {
      _controller.add(GizletInputState.idle);
    }
  }

  bool _onKey(KeyEvent event) {
    final physical = event.physicalKey;
    if (event is KeyUpEvent) {
      if (_down.remove(physical)) {
        if (!_controller.isClosed) {
          _controller.add(GizletInputState(buttons: _buttonsBitmask()));
        }
        return true;
      }
      return false;
    }
    if (physical == PhysicalKeyboardKey.metaLeft ||
        physical == PhysicalKeyboardKey.metaRight) {
      _clear();
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return false;
    }
    if (_textMode && !_arrows.contains(physical)) {
      return false;
    }
    final button = _keys[physical];
    if (button == null) return false;
    if (event is KeyDownEvent) {
      final wasDown = _down.contains(physical);
      _down.add(physical);
      if (!_controller.isClosed) {
        _controller.add(
          GizletInputState(
            buttons: _buttonsBitmask(),
            presses: wasDown ? 0 : button.bit,
          ),
        );
      }
      return true;
    }
    return event is KeyRepeatEvent && _down.contains(physical);
  }

  void dispose() {
    _active.remove(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _down.clear();
    _controller.close();
  }
}
