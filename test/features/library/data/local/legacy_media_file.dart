import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

/// Writes photos the way web versions before 2026-12-25 did.
Future<void> writeLegacyMediaFile(
  DatabaseFactory factory,
  String path,
  Map<String, List<int>> photos,
) async {
  final database = await factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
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
  for (final MapEntry(key: path, value: bytes) in photos.entries) {
    await database.insert('media_blobs', {
      'relative_path': path,
      'bytes': Uint8List.fromList(bytes),
      'byte_size': bytes.length,
      'updated_at': '2026-12-01T00:00:00.000Z',
    });
  }
}
