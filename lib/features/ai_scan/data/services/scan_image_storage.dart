import 'dart:typed_data';

/// Whether [bytes] are a WebP picture; every other scan picture is a JPEG.
bool isWebpImage(Uint8List bytes) =>
    bytes.length >= 12 &&
    String.fromCharCodes(bytes, 0, 4) == 'RIFF' &&
    String.fromCharCodes(bytes, 8, 12) == 'WEBP';

String scanImageExtension(Uint8List bytes) =>
    isWebpImage(bytes) ? 'webp' : 'jpg';

abstract interface class ScanImageStorage {
  /// Saves a prepared scan picture (WebP or JPEG) and returns its path.
  Future<String> saveImage(Uint8List bytes);

  Future<Uint8List> readBytes(String localPath);

  /// Removes an image that was written but never committed to the Library.
  Future<void> delete(String localPath);
}

class ScanImageStorageException implements Exception {
  const ScanImageStorageException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() {
    final rootCause = cause;
    return rootCause == null
        ? 'ScanImageStorageException: $message'
        : 'ScanImageStorageException: $message Cause: $rootCause';
  }
}
