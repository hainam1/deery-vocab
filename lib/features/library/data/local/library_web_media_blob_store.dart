import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'library_indexed_db_media_records.dart';
import 'library_legacy_media_store.dart';
import 'library_media_blob_store.dart';

final libraryWebMediaBlobStore = LibraryMediaBlobStore(
  records: IndexedDbLibraryMediaRecords(databaseName: 'capy_vocab_photos'),
  legacy: LibraryLegacyMediaStore(
    factory: databaseFactoryFfiWeb,
    path: '/capy_vocab_media.db',
  ),
);
