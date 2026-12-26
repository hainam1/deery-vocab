import 'dart:typed_data';

import 'package:capy_vocab/features/library/application/library_device_storage_cleaner.dart';
import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/library/application/library_photo_note_deletion_service.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('removes only pictures the cloud confirms it holds', () async {
    final device = _Device({'a.webp': 10, 'b.webp': 20, 'c.webp': 40});
    final result = await LibraryDeviceStorageCleaner(
      localMedia: device,
      purger: device,
      existsInCloud: (path) async => path != 'cloud/b.webp',
    ).clean([
      _asset(1, 'a.webp', remote: 'cloud/a.webp'),
      _asset(2, 'b.webp', remote: 'cloud/b.webp'), // marked synced, but gone
      _asset(3, 'c.webp'), // never uploaded
      _asset(4, 'd.webp', remote: 'cloud/d.webp'), // not on this device
    ]);

    expect(device.files.keys, {'b.webp', 'c.webp'});
    expect(result.removedPhotos, 1);
    expect(result.freedBytes, 10);
    expect(result.keptPhotos, 2);
  });

  test('losing the connection part-way removes nothing', () async {
    final device = _Device({for (var i = 1; i <= 12; i++) '$i.webp': 5});
    final cleaner = LibraryDeviceStorageCleaner(
      localMedia: device,
      purger: device,
      existsInCloud: (path) async =>
          path == 'cloud/12' ? throw Exception('offline') : true,
    );

    await expectLater(
      cleaner.clean([
        for (var i = 1; i <= 12; i++) _asset(i, '$i.webp', remote: 'cloud/$i'),
      ]),
      throwsException,
    );
    expect(device.files, hasLength(12));
  });
}

MediaAsset _asset(int id, String path, {String? remote}) => MediaAsset(
      id: '00000000-0000-4000-8000-${id.toString().padLeft(12, '0')}',
      userId: '00000000-0000-4000-8000-0000000000aa',
      contentHashSha256: 'a' * 64,
      displayRelativePath: path,
      remoteDisplayPath: remote,
      mimeType: 'image/webp',
      width: 4,
      height: 4,
      orientation: 0,
      byteSizeDisplay: 10,
      preprocessingVersion: 'scan-webp-v1',
      captureSource: CaptureSource.gallery,
      createdAt: DateTime.utc(2026, 12, 24),
      syncStatus: SyncStatus.synced,
    );

final class _Device implements LibraryMediaLoader, LibraryManagedMediaPurger {
  _Device(this.files);

  final Map<String, int> files;

  @override
  Future<int> sizeBytes(String relativePath) async =>
      files[relativePath] ??
      (throw const LibraryMediaLoadException('missing on this device'));

  @override
  Future<Uint8List> readBytes(String relativePath) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAll(Iterable<String> relativePaths) async =>
      relativePaths.toList().forEach(files.remove);
}
