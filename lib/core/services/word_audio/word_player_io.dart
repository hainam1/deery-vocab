import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

/// Plays one spoken word at a time, and keeps words on the device so that they
/// can be heard again without a connection.
class WordPlayer {
  WordPlayer({
    Future<Directory> Function()? cacheFolder,
    this.mostBytes = 40 * 1024 * 1024,
  }) : _cacheFolder = cacheFolder ?? getApplicationCacheDirectory;

  final Future<Directory> Function() _cacheFolder;

  /// Space for about 5,000 words.
  final int mostBytes;
  AudioPlayer? _player;

  /// A word prepared here can be heard without a connection.
  bool get keepsFiles => true;

  /// Browsers need a tap before the first sound; phones do not.
  void prepare() {}

  Future<void> play(Uint8List bytes) async {
    final player = _player ??= AudioPlayer();
    await player.stop();
    await player.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
  }

  Future<void> stop() async => _player?.stop();

  Future<Directory> _folder() async =>
      Directory('${(await _cacheFolder()).path}/word_audio');

  Future<File> _file(String path) async =>
      File('${(await _folder()).path}/$path');

  Future<bool> has(String path) async => (await _file(path)).exists();

  Future<Uint8List?> read(String path) async {
    final file = await _file(path);
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<void> save(String path, Uint8List bytes) async {
    final file = await _file(path);
    await file.parent.create(recursive: true);
    // Renamed when complete, so that a half written word is never played.
    final part = await File('${file.path}.part').writeAsBytes(bytes);
    await part.rename(file.path);
  }

  /// Deletes the oldest files when they take too much space. They are
  /// downloaded again when somebody wants to hear them.
  Future<void> trim() async {
    final folder = await _folder();
    if (!await folder.exists()) return;
    final files = <(File, FileStat)>[];
    var bytes = 0;
    await for (final entry in folder.list(recursive: true)) {
      if (entry is! File) continue;
      final stat = await entry.stat();
      files.add((entry, stat));
      bytes += stat.size;
    }
    if (bytes <= mostBytes) return;
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    // A little more than needed, so that the next words do not start it again.
    for (final (file, stat) in files) {
      if (bytes <= mostBytes * 0.9) return;
      await file.delete();
      bytes -= stat.size;
    }
  }
}
