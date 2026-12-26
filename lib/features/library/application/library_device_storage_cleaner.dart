import '../domain/entities/media_asset.dart';
import 'library_media_loader.dart';
import 'library_photo_note_deletion_service.dart';

final class LibraryDeviceStorageCleanup {
  const LibraryDeviceStorageCleanup({
    required this.removedPhotos,
    required this.freedBytes,
    required this.keptPhotos,
  });

  final int removedPhotos;
  final int freedBytes;

  /// Pictures left on the device because the cloud does not hold them.
  final int keptPhotos;
}

/// Frees device space by removing pictures the cloud can give back.
///
/// The cloud is asked about every picture first: a stale "synced" mark must
/// never cost someone the only copy of a photo. A failed question (offline)
/// aborts before anything is removed.
final class LibraryDeviceStorageCleaner {
  const LibraryDeviceStorageCleaner({
    required LibraryMediaLoader localMedia,
    required LibraryManagedMediaPurger purger,
    required Future<bool> Function(String objectPath) existsInCloud,
  })  : _localMedia = localMedia,
        _purger = purger,
        _existsInCloud = existsInCloud;

  static const _batchSize = 8;

  final LibraryMediaLoader _localMedia;
  final LibraryManagedMediaPurger _purger;
  final Future<bool> Function(String objectPath) _existsInCloud;

  Future<LibraryDeviceStorageCleanup> clean(List<MediaAsset> assets) async {
    final removable = <String>{};
    var removedPhotos = 0;
    var freedBytes = 0;
    var keptPhotos = 0;
    for (var start = 0; start < assets.length; start += _batchSize) {
      final batch = await Future.wait(
        assets.skip(start).take(_batchSize).map((asset) async {
          final size = await _sizeOnDevice(asset.displayRelativePath);
          final remotePath = asset.remoteDisplayPath;
          return (
            path: asset.displayRelativePath,
            size: size,
            isInCloud: size != null &&
                remotePath != null &&
                await _existsInCloud(remotePath),
          );
        }),
      );
      for (final item in batch) {
        if (item.size == null) continue;
        if (!item.isInCloud) {
          keptPhotos++;
        } else if (removable.add(item.path)) {
          removedPhotos++;
          freedBytes += item.size!;
        }
      }
    }
    if (removable.isNotEmpty) await _purger.deleteAll(removable);
    return LibraryDeviceStorageCleanup(
      removedPhotos: removedPhotos,
      freedBytes: freedBytes,
      keptPhotos: keptPhotos,
    );
  }

  Future<int?> _sizeOnDevice(String relativePath) async {
    try {
      return await _localMedia.sizeBytes(relativePath);
    } on LibraryMediaLoadException {
      return null;
    }
  }
}
