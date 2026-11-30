import 'dart:io';

import 'storage.dart';

KeyValueStorage createStorage() => FileStorage(Directory(_saveDir()));

String _saveDir() {
  final env = Platform.environment;
  final gizlet = env['GIZLET_SAVE_DIR'];
  if (gizlet != null && gizlet.isNotEmpty) return gizlet;
  final home = env['HOME'] ?? Directory.systemTemp.path;
  if (Platform.isMacOS) {
    return '$home/Library/Application Support/io.gizlet.live';
  }
  final data = env['XDG_DATA_HOME'];
  return '${data != null && data.isNotEmpty ? data : '$home/.local/share'}/io.gizlet.live';
}

class FileStorage implements KeyValueStorage {
  FileStorage(this.directory);

  final Directory directory;

  File _file(String key) => File('${directory.path}/$key.json');

  @override
  String get importPath => '${directory.path}/channels.m3u';

  @override
  Future<String?> read(String key) async {
    try {
      final file = _file(key);
      return await file.exists() ? await file.readAsString() : null;
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    await directory.create(recursive: true);
    final target = _file(key);
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(value, flush: true);
    await temp.rename(target.path);
  }

  @override
  Future<String?> readImport() async {
    try {
      final file = File(importPath);
      return await file.exists() ? await file.readAsString() : null;
    } on FileSystemException {
      return null;
    }
  }
}
