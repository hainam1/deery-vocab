@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:capy_vocab/features/library/data/local/library_indexed_db_media_records.dart';
import 'package:capy_vocab/features/library/data/local/library_legacy_media_store.dart';
import 'package:capy_vocab/features/library/data/local/library_media_blob_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:web/web.dart' as web;

import 'legacy_media_file.dart';

void main() {
  late String name;

  setUp(() => name = 'media_test_${DateTime.now().microsecondsSinceEpoch}');
  tearDown(() {
    web.window.indexedDB.deleteDatabase(name);
    web.window.indexedDB.deleteDatabase('${name}_old');
  });

  IndexedDbLibraryMediaRecords open() =>
      IndexedDbLibraryMediaRecords(databaseName: name);

  test('stores photos in IndexedDB across connections', () async {
    final records = open();
    expect(await records.read('a'), isNull);
    expect(await records.size('a'), isNull);
    expect(await records.isSettled('a'), isFalse);

    // A view on a larger buffer: only the view belongs to the photo.
    final view =
        Uint8List.sublistView(Uint8List.fromList([0, 1, 2, 3, 0]), 1, 4);
    await records.write('a', view);
    expect(await open().read('a'), [1, 2, 3]);
    expect(await open().size('a'), 3);
    expect(await open().isSettled('a'), isTrue);

    await records.write('a', Uint8List.fromList([9]));
    await records.write('b', Uint8List(300 * 1024));
    expect(await records.read('a'), [9]);
    expect(await records.size('b'), 300 * 1024);
    expect(await records.paths(), {'a', 'b'});
  });

  test('a deleted or newer photo is not replaced by its old copy', () async {
    final records = open();
    final old = Uint8List.fromList([1]);
    await records.write('kept', Uint8List.fromList([2, 2]));
    await records.write('deleted', old);
    await records.delete('deleted');
    await records.delete('never here');
    for (final path in ['kept', 'deleted', 'never here', 'old']) {
      await records.moveIn(path, old);
      expect(await records.isSettled(path), isTrue);
    }

    expect(await records.read('kept'), [2, 2]);
    expect(await records.size('deleted'), 0);
    expect(await records.size('never here'), 0);
    expect(await records.paths(), {'kept', 'old'});
    expect(
      await records.seenPaths(),
      {'kept', 'deleted', 'never here', 'old'},
    );

    await records.write('deleted', old);
    expect(await records.read('deleted'), old);
  });

  test('moves the photos out of the old SQLite file and frees it', () async {
    final factory = createDatabaseFactoryFfiWeb(
      options: SqfliteFfiWebOptions(
        sqlite3WasmUri: Uri.parse('assets/web/sqlite3.wasm'),
        indexedDbName: '${name}_old',
      ),
      noWebWorker: true,
    );
    await writeLegacyMediaFile(factory, 'media.db', {
      'a': List.filled(50000, 1),
      'b': List.filled(60000, 2),
    });

    await _sqliteWrites();
    expect(await _count('${name}_old', 'blocks'), greaterThan(0));

    final store = LibraryMediaBlobStore(
      records: open(),
      legacy: LibraryLegacyMediaStore(factory: factory, path: '/media.db'),
    );
    expect(await store.size('b'), 60000);
    await store.moveOldPhotos();
    expect(await store.read('a'), List.filled(50000, 1));
    expect(await open().paths(), {'a', 'b'});

    await _sqliteWrites();
    expect(await _count('${name}_old', 'files'), 0);
    expect(await _count('${name}_old', 'blocks'), 0);
  }, timeout: const Timeout(Duration(minutes: 1)));
}

/// SQLite for the web changes the browser's copy just after a call returns.
Future<void> _sqliteWrites() =>
    Future<void>.delayed(const Duration(milliseconds: 500));

/// How many records SQLite for the web has in one of its IndexedDB stores.
Future<int> _count(String databaseName, String store) async {
  final opening = web.window.indexedDB.open(databaseName);
  await web.EventStreamProviders.successEvent.forTarget(opening).first;
  final database = opening.result! as web.IDBDatabase;
  final counting = database.transaction(store.toJS).objectStore(store).count();
  await web.EventStreamProviders.successEvent.forTarget(counting).first;
  database.close();
  return (counting.result! as JSNumber).toDartInt;
}
