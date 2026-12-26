import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

const _scaledPrefix = 'scaled_';

/// Removes the copies the system picker leaves in the cache folder for every
/// picture: `scaled_<name>` and the full-size `<name>` beside it or one folder
/// down. The app has already read the bytes, so nothing refers to them.
Future<void> deletePickedImageCopies({
  Future<Directory> Function()? temporaryDirectory,
}) async {
  try {
    final cache = await (temporaryDirectory ?? getTemporaryDirectory)();
    final entries = await cache.list(followLinks: false).toList();
    final scaled = entries
        .whereType<File>()
        .where((file) => _name(file).startsWith(_scaledPrefix))
        .toList(growable: false);
    for (final file in scaled) {
      final original = _name(file).substring(_scaledPrefix.length);
      if (original.isEmpty) continue;
      await _deleteIfPresent(File(_join(cache, original)));
      for (final folder in entries.whereType<Directory>()) {
        final copy = File(_join(folder, original));
        if (!await copy.exists()) continue;
        await copy.delete();
        if (await folder.list().isEmpty) await folder.delete();
      }
      await _deleteIfPresent(file);
    }
  } on Object catch (error) {
    // Leftovers only cost space; they must never fail a scan.
    debugPrint('Picked image cleanup failed (${error.runtimeType}).');
  }
}

Future<void> _deleteIfPresent(File file) async {
  if (await file.exists()) await file.delete();
}

String _join(Directory folder, String name) =>
    '${folder.path}${Platform.pathSeparator}$name';

String _name(FileSystemEntity entity) =>
    entity.path.split(Platform.pathSeparator).last;
