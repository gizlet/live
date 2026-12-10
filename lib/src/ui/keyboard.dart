import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

import '../desktop_input.dart';
import '../environment.dart';
import 'strings.dart';
import 'theme.dart';

enum _Action { insert, shift, symbols, space, backspace, done }

class _Key {
  const _Key(
    this.label, {
    this.flex = 2,
    this.action = _Action.insert,
    this.icon,
  }) : value = label;
  final String label;
  final String value;
  final int flex;
  final _Action action;
  final IconData? icon;
}

enum _Layer { lower, upper, symbols }

List<_Key> _chars(String source) => [
  for (final char in source.split('')) _Key(char),
];

/// D-pad friendly keyboard. A types, B closes, and a desktop keyboard works too.
class OnScreenKeyboard extends StatefulWidget {
  const OnScreenKeyboard({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onDone,
    this.placeholder = '',
  });

  final String label;
  final String value;
  final String placeholder;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;

  @override
  State<OnScreenKeyboard> createState() => _OnScreenKeyboardState();
}

class _OnScreenKeyboardState extends State<OnScreenKeyboard>
    with SingleTickerProviderStateMixin {
  final focusNode = FocusNode(debugLabel: 'keyboard');
  late final caret = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true);
  late String text = widget.value;
  _Layer layer = _Layer.lower;
  int row = 2;
  int column = 0;

  static final _quick = [
    const _Key('https://', flex: 3),
    const _Key('http://', flex: 3),
    const _Key('www.', flex: 2),
    const _Key('.com', flex: 2),
    const _Key('.m3u8', flex: 3),
    const _Key('.mp3', flex: 2),
  ];

  List<List<_Key>> get rows {
    final actions = [
      _Key(
        layer == _Layer.symbols ? 'ABC' : '',
        action: _Action.shift,
        icon: layer == _Layer.symbols
            ? null
            : (layer == _Layer.upper
                  ? Icons.keyboard_capslock_rounded
                  : Icons.arrow_upward_rounded),
      ),
      _Key(layer == _Layer.symbols ? 'abc' : '#+=', action: _Action.symbols),
      _Key(strings.space, flex: 6, action: _Action.space),
      const _Key(
        '',
        flex: 3,
        action: _Action.backspace,
        icon: Icons.backspace_outlined,
      ),
      _Key(strings.done, flex: 3, action: _Action.done),
    ];
    return switch (layer) {
      _Layer.lower => [
        _quick,
        _chars('1234567890'),
        _chars('qwertyuiop'),
        _chars('asdfghjkl-'),
        _chars('zxcvbnm./:'),
        actions,
      ],
      _Layer.upper => [
        _quick,
        _chars('1234567890'),
        _chars('QWERTYUIOP'),
        _chars('ASDFGHJKL_'),
        _chars('ZXCVBNM./:'),
        actions,
      ],
      _Layer.symbols => [
        _quick,
        _chars('1234567890'),
        _chars('!@#\$%^&*()'),
        _chars('-_=+[]{};\''),
        _chars('?/:.,<>|~"'),
        actions,
      ],
    };
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    caret.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void setText(String next) {
    setState(() => text = next);
    widget.onChanged(next);
  }

  void insert(String value) {
    setText(text + value);
    if (layer == _Layer.upper) setState(() => layer = _Layer.lower);
  }

  void press(_Key key) {
    switch (key.action) {
      case _Action.insert:
        insert(key.value);
      case _Action.space:
        insert(' ');
      case _Action.backspace:
        if (text.isNotEmpty) {
          final runes = text.runes.toList()..removeLast();
          setText(String.fromCharCodes(runes));
        }
      case _Action.shift:
        setState(
          () => layer = layer == _Layer.lower ? _Layer.upper : _Layer.lower,
        );
      case _Action.symbols:
        setState(
          () => layer = layer == _Layer.symbols ? _Layer.lower : _Layer.symbols,
        );
      case _Action.done:
        widget.onDone();
    }
  }

  double _center(List<_Key> keys, int index) {
    final total = keys.fold<int>(0, (sum, key) => sum + key.flex);
    var start = 0;
    for (var i = 0; i < index; i++) {
      start += keys[i].flex;
    }
    return (start + keys[index].flex / 2) / total;
  }

  void moveVertically(int delta) {
    final all = rows;
    final target = (row + delta).clamp(0, all.length - 1);
    if (target == row) return;
    final x = _center(all[row], column);
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < all[target].length; i++) {
      final distance = (_center(all[target], i) - x).abs();
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    setState(() {
      row = target;
      column = best;
    });
  }

  Future<void> paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final value = data?.text?.trim();
    if (value != null && value.isNotEmpty) setText(text + value);
  }

  Object? _onButton(GizletButtonIntent intent) {
    switch (intent.button) {
      case GizletButton.left:
      case GizletButton.right:
        final length = rows[row].length;
        final step = intent.button == GizletButton.left ? -1 : 1;
        setState(() => column = (column + step) % length);
      case GizletButton.up:
        moveVertically(-1);
      case GizletButton.down:
        moveVertically(1);
      case GizletButton.a:
        press(rows[row][column]);
      case GizletButton.b:
        widget.onDone();
      default:
        return true;
    }
    return true;
  }

  KeyEventResult _onTextKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.keyV &&
        (keyboard.isMetaPressed || keyboard.isControlPressed) &&
        !keyboard.isAltPressed) {
      if (event is KeyDownEvent) paste();
      return KeyEventResult.handled;
    }
    // When the desktop fallback or browser gizlet-input host claims the
    // keyboard as a virtual gamepad, leave non-modifier keys to that host so
    // D-pad/A/B drive this keyboard without colliding with direct text entry.
    if (DesktopGizletInput.isActive || isBrowserKeyboardGamepad()) {
      return KeyEventResult.ignored;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keyboard.isMetaPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed) {
      if (event is KeyDownEvent) widget.onDone();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace &&
        !keyboard.isMetaPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed) {
      press(const _Key('', action: _Action.backspace));
      return KeyEventResult.handled;
    }
    final character = event.character;
    if (character != null &&
        character.isNotEmpty &&
        !keyboard.isMetaPressed &&
        !keyboard.isControlPressed &&
        character.codeUnitAt(0) >= 0x20 &&
        character.codeUnitAt(0) != 0x7f) {
      setText(text + character);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final all = rows;
    return Actions(
      actions: {
        GizletButtonIntent: CallbackAction<GizletButtonIntent>(
          onInvoke: _onButton,
        ),
      },
      child: Focus(
        focusNode: focusNode,
        onKeyEvent: _onTextKey,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: const BoxDecoration(
            color: Palette.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            border: Border(top: BorderSide(color: Palette.outline, width: 1.5)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    widget.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Palette.muted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    strings.keyboardHint,
                    style: const TextStyle(fontSize: 10, color: Palette.muted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Palette.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Palette.accent, width: 1.5),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    children: [
                      Text(
                        text.isEmpty ? widget.placeholder : text,
                        style: TextStyle(
                          fontSize: 14,
                          color: text.isEmpty ? Palette.muted : Palette.text,
                        ),
                      ),
                      FadeTransition(
                        opacity: caret,
                        child: Container(
                          width: 2,
                          height: 18,
                          margin: const EdgeInsets.only(left: 1),
                          color: Palette.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (var r = 0; r < all.length; r++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      for (var c = 0; c < all[r].length; c++)
                        Expanded(
                          flex: all[r][c].flex,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: _KeyCap(
                              keyCap: all[r][c],
                              selected: r == row && c == column,
                              onTap: () {
                                setState(() {
                                  row = r;
                                  column = c;
                                });
                                press(all[r][c]);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({
    required this.keyCap,
    required this.selected,
    required this.onTap,
  });

  final _Key keyCap;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = keyCap.action != _Action.insert || keyCap.value.length > 1;
    final done = keyCap.action == _Action.done;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected || done ? Palette.accentGradient : null,
          color: selected || done
              ? null
              : (special ? Palette.outline : Palette.raised),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: keyCap.icon != null
            ? Icon(keyCap.icon, size: 15, color: Colors.white)
            : Text(
                keyCap.label,
                style: TextStyle(
                  fontSize: special ? 11 : 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}
