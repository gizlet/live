import 'environment_io.dart'
    if (dart.library.js_interop) 'environment_web.dart'
    as backend;

/// The profile language Gizlet OS passes to apps, such as `zh-CN` or `en`.
String? gizletLanguage() => backend.gizletLanguage();

/// Whether the app runs on a Gizlet handheld, started by Gizlet OS.
bool isGizletDevice() => backend.isGizletDevice();

/// Whether Gizlet's device-input source is active on this host (the handheld
/// runner's `gizlet/input` channel or the browser page's `gizletInput`).
bool hasGizletInput() => backend.hasGizletInput();

/// Test hook for simulating the browser virtual-gamepad path in widget tests.
bool Function()? debugBrowserKeyboardGamepad;

/// Whether the browser's `gizletInput` host currently claims the keyboard as a
/// virtual gamepad (loaded with no standard gamepad connected).
bool isBrowserKeyboardGamepad() =>
    debugBrowserKeyboardGamepad?.call() ?? backend.isBrowserKeyboardGamepad();
