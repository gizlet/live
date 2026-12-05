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

/// Tells the browser host whether a text-entry overlay is active so typing does
/// not fire Gizlet buttons. No-op outside the browser.
void setGizletTextMode(bool on) => backend.setGizletTextMode(on);
