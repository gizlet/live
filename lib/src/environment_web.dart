import 'dart:js_interop';

@JS('globalThis.gizletInput')
external JSObject? get _gizletInput;

String? gizletLanguage() => null;

bool isGizletDevice() => false;

bool hasGizletInput() => _gizletInput != null;
