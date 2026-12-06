import 'dart:io';

import 'package:path_provider/path_provider.dart';

const _fileName = 'hat_finder_catalog_v1.json';

/// Widget tests run on a fake clock where real file I/O never completes.
final bool _disabled = Platform.environment.containsKey('FLUTTER_TEST');

Future<File> _cacheFile() async {
  final dir = await getApplicationSupportDirectory();
  return File('${dir.path}/$_fileName');
}

Future<String?> readCatalogCache() async {
  if (_disabled) return null;
  try {
    final file = await _cacheFile();
    if (!await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

/// Writes to a temp file first so a crash mid-write never leaves a
/// half-written catalog behind.
Future<void> writeCatalogCache(String contents) async {
  if (_disabled) return;
  try {
    final file = await _cacheFile();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  } catch (_) {
    // Saving is best effort.
  }
}

Future<void> deleteCatalogCache() async {
  if (_disabled) return;
  try {
    final file = await _cacheFile();
    if (await file.exists()) await file.delete();
  } catch (_) {}
}
