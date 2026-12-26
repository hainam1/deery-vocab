import 'dart:typed_data';

import '../../application/library_cloud_media_restore_service.dart';
import 'library_web_media_blob_store.dart';

LibraryLocalMediaWriter createLibraryLocalMediaWriter() =>
    const WebLibraryLocalMediaWriter();

final class WebLibraryLocalMediaWriter implements LibraryLocalMediaWriter {
  const WebLibraryLocalMediaWriter();

  @override
  Future<void> writeAtomically({
    required String relativePath,
    required Uint8List bytes,
  }) =>
      libraryWebMediaBlobStore.write(relativePath, bytes);
}
