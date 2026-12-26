import 'dart:io';
import 'dart:typed_data';

import 'package:capy_vocab/features/library/data/local/library_legacy_media_store.dart';
import 'package:capy_vocab/features/library/data/local/library_media_blob_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'legacy_media_file.dart';

void main() {
  sqfliteFfiInit();

  late Directory folder;
  late String oldPath;
  late _FakeRecords records;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('media_blob_store_');
    oldPath = '${folder.path}/media.db';
    records = _FakeRecords();
  });
  tearDown(() async {
    await databaseFactoryFfi.deleteDatabase(oldPath);
    await folder.delete(recursive: true);
  });

  /// One start of the app, or one more tab.
  LibraryMediaBlobStore start() => LibraryMediaBlobStore(
        records: records,
        legacy:
            LibraryLegacyMediaStore(factory: databaseFactoryFfi, path: oldPath),
      );
  Future<void> seed(Map<String, List<int>> photos) =>
      writeLegacyMediaFile(databaseFactoryFfi, oldPath, photos);
  bool oldFileExists() => File(oldPath).existsSync();

  test('keeps, replaces, lists and deletes photos', () async {
    final store = start();
    await store.write('capy_scans/a.jpg', _bytes([1, 2, 3]));
    await store.write('capy_scans/a.jpg', _bytes([4, 5]));
    expect(await store.read('capy_scans/a.jpg'), [4, 5]);
    expect(await store.size('capy_scans/a.jpg'), 2);
    expect(await store.exists('capy_scans/a.jpg'), isTrue);
    expect(await store.listPaths(), {'capy_scans/a.jpg'});

    await store.delete('capy_scans/a.jpg');
    expect(await store.exists('capy_scans/a.jpg'), isFalse);
    expect(await store.listPaths(), isEmpty);
    await expectLater(store.read('capy_scans/a.jpg'), throwsStateError);
    await expectLater(store.size('capy_scans/a.jpg'), throwsStateError);
    expect(oldFileExists(), isFalse, reason: 'must not be created');
  });

  test('rejects unsafe paths and empty photos', () async {
    final store = start();
    await expectLater(
      store.write('../escape.jpg', _bytes([1])),
      throwsArgumentError,
    );
    await expectLater(
      store.write('capy_scans/a.jpg', Uint8List(0)),
      throwsArgumentError,
    );
  });

  test('moves every old photo, then removes the old file', () async {
    await seed({
      'a': [1],
      'b': [2, 2],
      'c': [3, 3, 3]
    });
    final store = start();
    await store.moveOldPhotos();

    expect(records.photos, {
      'a': [1],
      'b': [2, 2],
      'c': [3, 3, 3]
    });
    expect(oldFileExists(), isFalse);
    expect(await store.read('b'), [2, 2]);

    // The next start has nothing to do and does not make the file again.
    await start().moveOldPhotos();
    expect(await start().read('c'), [3, 3, 3]);
    expect(oldFileExists(), isFalse);
  });

  test('storage full: keeps the old file, goes on at the next start', () async {
    await seed({
      'a': [1],
      'b': [2],
      'c': [3]
    });
    records.room = 1;
    final store = start();
    await store.moveOldPhotos();

    expect(records.photos, hasLength(1));
    expect(oldFileExists(), isTrue);
    expect(await store.read('c'), [3]);
    expect(await store.size('c'), 1);
    expect(await store.exists('c'), isTrue);
    expect(await store.listPaths(), {'a', 'b', 'c'});

    records.room = null;
    final moved = [...records.movedIn];
    await start().moveOldPhotos();
    expect(records.photos, {
      'a': [1],
      'b': [2],
      'c': [3]
    });
    expect(records.movedIn.skip(moved.length), isNot(contains(moved.first)));
    expect(oldFileExists(), isFalse);
  });

  test('a photo that arrives incomplete keeps the old file', () async {
    await seed({
      'a': [1, 2, 3]
    });
    records.cutShort = true;
    await start().moveOldPhotos();
    expect(oldFileExists(), isTrue);
  });

  test('a photo deleted before its turn does not come back', () async {
    await seed({
      'a': [1],
      'b': [2]
    });
    final store = start();
    records.beforeMoveIn = (path) async {
      records.beforeMoveIn = null;
      // This photo was already read from the old file, the other was not.
      await store.delete(path);
      await store.delete(path == 'a' ? 'b' : 'a');
      expect(await store.exists('a'), isFalse);
      await expectLater(store.read('b'), throwsStateError);
    };
    await store.moveOldPhotos();

    expect(records.photos, isEmpty);
    expect(oldFileExists(), isFalse);
    expect(await start().listPaths(), isEmpty);
  });

  test('a photo written during the move wins over its old version', () async {
    await seed({
      'a': [1]
    });
    final store = start();
    records.beforeMoveIn = (path) async {
      records.beforeMoveIn = null;
      await store.write('a', _bytes([9, 9]));
      await store.write('new', _bytes([7]));
    };
    await store.moveOldPhotos();

    expect(records.photos, {
      'a': [9, 9],
      'new': [7]
    });
    expect(oldFileExists(), isFalse);
  });

  test('two tabs move the same file at once', () async {
    final photos = {
      for (var i = 0; i < 20; i++) 'p$i': [i + 1]
    };
    await seed(photos);
    final first = start();
    final second = start();
    await Future.wait([
      first.moveOldPhotos(),
      second.moveOldPhotos(),
      for (final path in photos.keys) ...[
        first.read(path).then((bytes) => expect(bytes, photos[path])),
        second.read(path).then((bytes) => expect(bytes, photos[path])),
      ],
    ]);
    await start().moveOldPhotos();

    expect(records.photos, photos);
    expect(oldFileExists(), isFalse);
  });

  test('a photo that an older tab adds during the move is moved too', () async {
    await seed({
      'a': [1]
    });
    records.beforeMoveIn = (path) async {
      records.beforeMoveIn = null;
      await seed({
        'late': [5]
      });
    };
    await start().moveOldPhotos();
    expect(records.photos, {
      'a': [1],
      'late': [5]
    });
    expect(oldFileExists(), isFalse);
  });
}

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);

final class _FakeRecords implements LibraryMediaRecords {
  final photos = <String, Uint8List>{};
  final seen = <String, int>{};
  final movedIn = <String>[];

  /// How many photos fit, or null when there is no limit.
  int? room;
  bool cutShort = false;
  Future<void> Function(String path)? beforeMoveIn;

  @override
  Future<Uint8List?> read(String path) async => photos[path];

  @override
  Future<int?> size(String path) async {
    if (!seen.containsKey(path)) return null;
    return photos.containsKey(path) ? seen[path] : 0;
  }

  @override
  Future<Set<String>> paths() async => photos.keys.toSet();

  @override
  Future<Set<String>> seenPaths() async => seen.keys.toSet();

  @override
  Future<void> write(String path, Uint8List bytes) async {
    if (room == photos.length) throw StateError('full');
    photos[path] = cutShort ? bytes.sublist(1) : bytes;
    seen[path] = bytes.length;
  }

  @override
  Future<void> delete(String path) async {
    photos.remove(path);
    seen.putIfAbsent(path, () => 0);
  }

  @override
  Future<void> moveIn(String path, Uint8List bytes) async {
    movedIn.add(path);
    await beforeMoveIn?.call(path);
    if (!seen.containsKey(path)) await write(path, bytes);
  }

  @override
  Future<bool> isSettled(String path) async {
    if (!seen.containsKey(path)) return false;
    final bytes = photos[path];
    return bytes == null || bytes.length == seen[path];
  }
}
