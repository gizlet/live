import 'dart:io';

String? gizletLanguage() {
  final language = Platform.environment['GIZLET_LANG'];
  return language == null || language.isEmpty ? null : language;
}

bool isGizletDevice() =>
    Platform.isLinux &&
    (Platform.environment['GIZLET_APP_DIR']?.isNotEmpty ?? false);

bool hasGizletInput() => isGizletDevice();

bool isBrowserKeyboardGamepad() => false;
