import 'dart:async';
import 'dart:typed_data';

import 'package:capy_vocab/features/library/application/cloud_backed_library_media_loader.dart';
import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/library/domain/entities/library_enums.dart';
import 'package:capy_vocab/features/library/domain/entities/media_asset.dart';
import 'package:flutter_test/flutter_test.dart';

const _path = 'capy_scans/cloud_a.jpg';

final _asset = MediaAsset(
  id: '30000000-0000-4000-8000-000000000001',
  userId: '20000000-0000-4000-8000-000000000001',
  contentHashSha256: 'a' * 64,
  displayRelativePath: _path,
  remoteDisplayPath: '20000000-0000-4000-8000-000000000001/x/display.jpg',
  mimeType: 'image/jpeg',
  width: 1,
  height: 1,
  orientation: 0,
  byteSizeDisplay: 3,
  preprocessingVersion: 'v1',
  captureSource: CaptureSource.camera,
  createdAt: DateTime.utc(2026),
  syncStatus: SyncStatus.synced,
);

class _Disk implements LibraryMediaLoader {
  final files = <String, Uint8List>{};

  @override
  Future<Uint8List> readBytes(String relativePath) async =>
      files[relativePath] ??
      (throw const LibraryMediaLoadException('missing on this device'));

  @override
  Future<int> sizeBytes(String relativePath) async =>
      (await readBytes(relativePath)).length;
}

void main() {
  late _Disk disk;
  late int downloads;
  MediaAsset? synced;
  Exception? failure;

  CloudBackedLibraryMediaLoader build() => CloudBackedLibraryMediaLoader(
        local: disk,
        findSyncedAsset: (_) async => synced,
        download: (asset) async {
          downloads++;
          await Future<void>.delayed(Duration.zero);
          if (failure case final error?) throw error;
          disk.files[asset.displayRelativePath] = Uint8List.fromList([1, 2, 3]);
        },
      );

  setUp(() {
    disk = _Disk();
    downloads = 0;
    synced = _asset;
    failure = null;
  });

  test('ảnh của máy khác tự tải một lần rồi đọc trên máy', () async {
    final loader = build();
    final both = await Future.wait([
      loader.readBytes(_path),
      loader.readBytes(_path),
    ]);
    expect(both, everyElement([1, 2, 3]));
    await loader.readBytes(_path);
    expect(downloads, 1);
  });

  test('ảnh có sẵn trên máy không tải lại', () async {
    disk.files[_path] = Uint8List.fromList([9]);
    expect(await build().readBytes(_path), [9]);
    expect(downloads, 0);
  });

  test('chưa bật đồng bộ hoặc mất mạng thì báo thiếu ảnh, lần sau thử lại',
      () async {
    final loader = build();
    synced = null;
    await expectLater(
        loader.readBytes(_path), throwsA(isA<LibraryMediaLoadException>()));
    expect(downloads, 0);

    synced = _asset;
    failure = TimeoutException('offline');
    await expectLater(
        loader.readBytes(_path), throwsA(isA<LibraryMediaLoadException>()));
    failure = null;
    expect(await loader.readBytes(_path), [1, 2, 3]);
  });

  test('dung lượng chỉ tính ảnh thật sự có trên máy', () async {
    await expectLater(
        build().sizeBytes(_path), throwsA(isA<LibraryMediaLoadException>()));
    expect(downloads, 0);
  });
}
