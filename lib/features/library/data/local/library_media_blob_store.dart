import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/domain_validation.dart';
import 'library_legacy_media_store.dart';

/// Browser storage that holds one record per photo.
///
/// It remembers every path it has held or deleted. That is what stops the move
/// out of the old file from bringing a deleted photo back.
abstract interface class LibraryMediaRecords {
  Future<Uint8List?> read(String path);

  /// Null when the path was never seen here, zero when the photo was deleted.
  Future<int?> size(String path);

  /// The photos that are here now.
  Future<Set<String>> paths();

  /// Every path ever seen here, deleted ones included.
  Future<Set<String>> seenPaths();

  Future<void> write(String path, Uint8List bytes);

  Future<void> delete(String path);

  /// Stores a photo from the old file, unless the path was seen here before.
  Future<void> moveIn(String path, Uint8List bytes);

  /// Whether the old copy is no longer needed: the photo is here in its full
  /// length, or it was deleted.
  Future<bool> isSettled(String path);
}

/// The photos of the web Library, read one at a time.
///
/// They used to be in a SQLite file, which SQLite for the web loads into memory
/// as a whole. Photos still in that file move over in the background; until the
/// file is gone, reads fall back to it. Nothing is ever written to it.
final class LibraryMediaBlobStore {
  LibraryMediaBlobStore({
    required LibraryMediaRecords records,
    required LibraryLegacyMediaStore legacy,
  })  : _records = records,
        _legacy = legacy;

  final LibraryMediaRecords _records;
  final LibraryLegacyMediaStore _legacy;
  Future<void>? _move;

  Future<void> write(String relativePath, Uint8List bytes) async {
    final path = _open(relativePath);
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'must not be empty');
    }
    await _records.write(path, bytes);
  }

  Future<Uint8List> read(String relativePath) async {
    final path = _open(relativePath);
    final bytes = await _find(path, _records.read, _legacy.read);
    if (bytes == null) throw StateError('Library media is missing: $path');
    return bytes;
  }

  Future<int> size(String relativePath) async {
    final path = _open(relativePath);
    final size = await _find(path, _records.size, _legacy.size) ?? 0;
    if (size == 0) throw StateError('Library media is missing: $path');
    return size;
  }

  Future<bool> exists(String relativePath) async {
    final path = _open(relativePath);
    return (await _find(path, _records.size, _legacy.size) ?? 0) > 0;
  }

  Future<Set<String>> listPaths() async {
    unawaited(moveOldPhotos());
    // The old file first: a photo that moves meanwhile is then in the records.
    final old = await _legacy.listPaths();
    final seen = await _records.seenPaths();
    return Set.unmodifiable({
      ...await _records.paths(),
      ...old.difference(seen),
    });
  }

  Future<void> delete(String relativePath) =>
      _records.delete(_open(relativePath));

  String _open(String relativePath) {
    final path = requireRelativePath(relativePath, 'relativePath');
    unawaited(moveOldPhotos());
    return path;
  }

  Future<T?> _find<T>(
    String path,
    Future<T?> Function(String path) stored,
    Future<T?> Function(String path) old,
  ) async {
    if (await _records.size(path) == null) {
      try {
        final found = await old(path);
        if (found != null) return found;
      } catch (_) {
        // Another tab may have moved the photo and removed the old file.
        final moved = await stored(path);
        if (moved == null) rethrow;
        return moved;
      }
    }
    return stored(path);
  }

  /// Moves the photos out of the old file, then removes it. Runs once per
  /// start. When it fails, for example because storage is full, the old file
  /// stays in use and the next start goes on where this one stopped.
  Future<void> moveOldPhotos() => _move ??= _moveOldPhotos();

  Future<void> _moveOldPhotos() async {
    try {
      final settled = <String>{};
      // Asks again after a round: a tab with an older version of the app may
      // have added a photo.
      while (true) {
        final waiting = (await _legacy.listPaths()).difference(settled);
        if (waiting.isEmpty) break;
        for (final path in waiting) {
          await _moveOldPhoto(path);
          settled.add(path);
        }
      }
      await _legacy.remove();
    } catch (error) {
      debugPrint('Old Library photos stay where they are for now: $error');
    }
  }

  Future<void> _moveOldPhoto(String path) async {
    if (await _records.isSettled(path)) return;
    final bytes = await _legacy.read(path);
    if (bytes == null) throw StateError('Old photo cannot be read: $path');
    await _records.moveIn(path, bytes);
    if (!await _records.isSettled(path)) {
      throw StateError('Moved photo is not complete: $path');
    }
  }
}
