import 'package:gizlet_live/src/storage/storage.dart';

class MemoryStorage implements KeyValueStorage {
  final values = <String, String>{};
  String? playlist;

  @override
  String? get importPath => '/save/channels.m3u';

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> readImport() async => playlist;
}
