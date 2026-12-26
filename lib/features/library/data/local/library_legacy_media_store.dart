import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
// ignore: implementation_imports
import 'package:sqflite_common_ffi_web/src/import.dart'
    show SqfliteDatabaseFactoryMixin;

/// The SQLite file that held the web photos until 2026-12. It is only read,
/// and then removed.
final class LibraryLegacyMediaStore {
  LibraryLegacyMediaStore({
    required DatabaseFactory factory,
    required this.path,
  }) : _factory = factory;

  final DatabaseFactory _factory;

  /// Absolute, because [_invoke] passes it on as it is.
  final String path;
  Future<Database?>? _database;

  Future<Database?> _openIfPresent() async {
    final opening = _database ??= _openExisting();
    try {
      return await opening;
    } catch (_) {
      if (identical(_database, opening)) _database = null;
      rethrow;
    }
  }

  Future<Database?> _openExisting() async {
    if (!await _invoke<bool>('databaseExists')) return null;
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        // Only for a file that is empty, because a tab was closed while making
        // it or another tab removed it just now. It is then found empty, and
        // removed.
        onCreate: (database, version) => database.execute('''
          CREATE TABLE media_blobs (
            relative_path TEXT PRIMARY KEY,
            bytes BLOB NOT NULL,
            byte_size INTEGER NOT NULL CHECK (byte_size > 0),
            updated_at TEXT NOT NULL
          )
        '''),
      ),
    );
  }

  Future<List<Map<String, Object?>>> _select(
    String column, [
    String? relativePath,
  ]) async {
    final database = await _openIfPresent();
    if (database == null) return const [];
    return database.query(
      'media_blobs',
      columns: [column],
      where: relativePath == null ? null : 'relative_path = ?',
      whereArgs: relativePath == null ? null : [relativePath],
    );
  }

  Future<Uint8List?> read(String relativePath) async {
    final rows = await _select('bytes', relativePath);
    return rows.isEmpty
        ? null
        : Uint8List.fromList(rows.single['bytes']! as List<int>);
  }

  Future<int?> size(String relativePath) async {
    final rows = await _select('byte_size', relativePath);
    return rows.isEmpty ? null : rows.single['byte_size']! as int;
  }

  Future<Set<String>> listPaths() async => {
        for (final row in await _select('relative_path'))
          row['relative_path']! as String,
      };

  /// Deletes the file and with it the space it takes in the browser. SQLite for
  /// the web does this just after the call returns, so a tab closed right then
  /// can leave the file. The next start finds it and removes it again.
  Future<void> remove() async {
    final database = await _openIfPresent();
    if (database == null) return;
    // From here on nothing in this tab opens the file, and so creates it, again.
    _database = Future.value();
    await database.close();
    await _invoke<void>('deleteDatabase');
  }

  /// In a Wasm build `DatabaseFactory` makes a page address of the path. SQLite
  /// opens the right file with it, but does not find or delete it. So these two
  /// calls go around that step.
  Future<T> _invoke<T>(String method) =>
      (_factory as SqfliteDatabaseFactoryMixin)
          .invokeMethod<T>(method, {'path': path});
}
