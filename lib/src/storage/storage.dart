import 'storage_io.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as backend;

abstract class KeyValueStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);

  /// Location where the user can drop a `channels.m3u` playlist, if any.
  String? get importPath;

  Future<String?> readImport();

  static KeyValueStorage create() => backend.createStorage();
}
