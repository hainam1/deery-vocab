import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'library_media_blob_store.dart';

const _photosStore = 'photos';
const _seenStore = 'seen';

/// [LibraryMediaRecords] in an IndexedDB database of its own.
///
/// `photos` holds the bytes by path. `seen` holds the length by path and keeps
/// the entry after a delete. Every change is one transaction over both, which
/// the browser also keeps apart from other tabs.
final class IndexedDbLibraryMediaRecords implements LibraryMediaRecords {
  IndexedDbLibraryMediaRecords({required this.databaseName});

  final String databaseName;
  Future<web.IDBDatabase>? _database;

  @override
  Future<Uint8List?> read(String path) => _run('readonly', (photos, seen) {
        final photo = photos.get(path.toJS);
        return () => _bytes(photo);
      });

  @override
  Future<int?> size(String path) => _run('readonly', (photos, seen) {
        final size = seen.get(path.toJS);
        final photo = photos.getKey(path.toJS);
        return () {
          if (size.result == null) return null;
          return photo.result == null ? 0 : _int(size);
        };
      });

  @override
  Future<Set<String>> paths() => _run('readonly', (photos, seen) {
        final keys = photos.getAllKeys();
        return () => _strings(keys);
      });

  @override
  Future<Set<String>> seenPaths() => _run('readonly', (photos, seen) {
        final keys = seen.getAllKeys();
        return () => _strings(keys);
      });

  @override
  Future<void> write(String path, Uint8List bytes) =>
      _run('readwrite', (photos, seen) {
        _put(photos, seen, path, bytes);
        return () {};
      });

  @override
  Future<void> delete(String path) => _run('readwrite', (photos, seen) {
        photos.delete(path.toJS);
        // Writes only when it must, so that deleting works on a full disk.
        _ifUnseen(seen, path, () => seen.put(0.toJS, path.toJS));
        return () {};
      });

  @override
  Future<void> moveIn(String path, Uint8List bytes) =>
      _run('readwrite', (photos, seen) {
        _ifUnseen(seen, path, () => _put(photos, seen, path, bytes));
        return () {};
      });

  @override
  Future<bool> isSettled(String path) => _run('readonly', (photos, seen) {
        final size = seen.get(path.toJS);
        final photo = photos.get(path.toJS);
        return () {
          if (size.result == null) return false;
          final bytes = _bytes(photo);
          return bytes == null || bytes.length == _int(size);
        };
      });

  void _put(
    web.IDBObjectStore photos,
    web.IDBObjectStore seen,
    String path,
    Uint8List bytes,
  ) {
    // Copied, because the browser would store the whole buffer behind a view.
    photos.put(Uint8List.fromList(bytes).toJS, path.toJS);
    seen.put(bytes.length.toJS, path.toJS);
  }

  void _ifUnseen(
    web.IDBObjectStore seen,
    String path,
    void Function() action,
  ) {
    final key = seen.getKey(path.toJS);
    key.onsuccess = ((web.Event _) {
      if (key.result == null) action();
    }).toJS;
  }

  Uint8List? _bytes(web.IDBRequest request) =>
      (request.result as JSUint8Array?)?.toDart;

  int _int(web.IDBRequest request) => (request.result! as JSNumber).toDartInt;

  Set<String> _strings(web.IDBRequest request) => {
        for (final key in (request.result! as JSArray<JSString>).toDart)
          key.toDart,
      };

  /// [start] sends the requests and returns how to read their results, which
  /// happens once the transaction is really stored.
  Future<T> _run<T>(
    String mode,
    T Function() Function(web.IDBObjectStore photos, web.IDBObjectStore seen)
        start,
  ) async {
    final transaction = (await _open()).transaction(
      [_photosStore.toJS, _seenStore.toJS].toJS,
      mode,
      // On disk before the old copy is removed.
      web.IDBTransactionOptions(durability: 'strict'),
    );
    final done = Completer<void>();
    transaction.oncomplete = ((web.Event _) => done.complete()).toJS;
    transaction.onabort =
        ((web.Event _) => done.completeError(_failure(transaction.error))).toJS;
    final T Function() result;
    try {
      result = start(
        transaction.objectStore(_photosStore),
        transaction.objectStore(_seenStore),
      );
    } catch (_) {
      done.future.ignore();
      transaction.abort();
      rethrow;
    }
    await done.future;
    return result();
  }

  Future<web.IDBDatabase> _open() async {
    final opening = _database ??= _connect();
    try {
      return await opening;
    } catch (_) {
      if (identical(_database, opening)) _database = null;
      rethrow;
    }
  }

  Future<web.IDBDatabase> _connect() {
    final opened = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(databaseName, 1);
    request.onupgradeneeded = ((web.Event _) {
      final database = request.result! as web.IDBDatabase;
      database.createObjectStore(_photosStore);
      database.createObjectStore(_seenStore);
    }).toJS;
    request.onerror =
        ((web.Event _) => opened.completeError(_failure(request.error))).toJS;
    request.onsuccess = ((web.Event _) {
      final database = request.result! as web.IDBDatabase;
      // A browser may drop the connection, Safari does so in the background.
      database.onclose = ((web.Event _) => _database = null).toJS;
      // A newer version of the app in another tab needs this one to let go.
      database.onversionchange = ((web.Event _) {
        database.close();
        _database = null;
      }).toJS;
      opened.complete(database);
    }).toJS;
    return opened.future;
  }

  StateError _failure(web.DOMException? error) => StateError(
        'Library media storage failed: ${error?.name} ${error?.message}',
      );
}
