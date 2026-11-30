import 'environment_io.dart'
    if (dart.library.js_interop) 'environment_web.dart'
    as backend;

/// The profile language Gizlet OS passes to apps, such as `zh-CN` or `en`.
String? gizletLanguage() => backend.gizletLanguage();

/// Whether the app runs on a Gizlet handheld, started by Gizlet OS.
bool isGizletDevice() => backend.isGizletDevice();
