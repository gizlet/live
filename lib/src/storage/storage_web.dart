import 'package:web/web.dart' as web;

import 'storage.dart';

KeyValueStorage createStorage() => _LocalStorage();

class _LocalStorage implements KeyValueStorage {
  static const _prefix = 'io.gizlet.live.';

  @override
  String? get importPath => null;

  @override
  Future<String?> read(String key) async =>
      web.window.localStorage.getItem('$_prefix$key');

  @override
  Future<void> write(String key, String value) async =>
      web.window.localStorage.setItem('$_prefix$key', value);

  @override
  Future<String?> readImport() async => null;
}
