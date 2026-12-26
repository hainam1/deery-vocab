import 'dart:typed_data';

import '../domain/entities/media_asset.dart';
import 'library_media_loader.dart';

/// Reads local media first and fetches a picture taken on another device the
/// first time it is shown. Afterwards it is available offline.
final class CloudBackedLibraryMediaLoader implements LibraryMediaLoader {
  CloudBackedLibraryMediaLoader({
    required LibraryMediaLoader local,
    required Future<MediaAsset?> Function(String relativePath) findSyncedAsset,
    required Future<void> Function(MediaAsset asset) download,
  })  : _local = local,
        _findSyncedAsset = findSyncedAsset,
        _download = download;

  final LibraryMediaLoader _local;
  final Future<MediaAsset?> Function(String relativePath) _findSyncedAsset;
  final Future<void> Function(MediaAsset asset) _download;
  final Map<String, Future<bool>> _downloads = {};

  @override
  Future<Uint8List> readBytes(String relativePath) async {
    try {
      return await _local.readBytes(relativePath);
    } on LibraryMediaLoadException {
      final downloaded = await (_downloads[relativePath] ??=
          _fetch(relativePath).whenComplete(() {
        // A block body: returning the removed future would wait on itself.
        _downloads.remove(relativePath);
      }));
      if (!downloaded) rethrow;
      return _local.readBytes(relativePath);
    }
  }

  /// Reports only what is really on this device.
  @override
  Future<int> sizeBytes(String relativePath) => _local.sizeBytes(relativePath);

  Future<bool> _fetch(String relativePath) async {
    try {
      final asset = await _findSyncedAsset(relativePath);
      if (asset?.remoteDisplayPath == null) return false;
      await _download(asset!);
      return true;
    } on Exception {
      // Offline or refused: the caller keeps its "missing picture" state.
      return false;
    }
  }
}
