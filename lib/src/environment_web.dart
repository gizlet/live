import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('globalThis.gizletInput')
external JSObject? get _gizletInput;

String? gizletLanguage() => null;

bool isGizletDevice() => false;

bool hasGizletInput() => _gizletInput != null;

void setGizletTextMode(bool on) {
  final input = _gizletInput;
  if (input != null && input.has('setTextMode')) {
    input.callMethod('setTextMode'.toJS, on.toJS);
  }
}
