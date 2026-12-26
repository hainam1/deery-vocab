import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Plays one spoken word at a time. The browser keeps the files by itself.
class WordPlayer {
  web.AudioContext? _context;
  web.AudioBufferSourceNode? _source;
  int _request = 0;
  bool _prepared = false;

  /// Phone browsers allow sound only from inside a tap. The first tap anywhere
  /// opens the sound, and a word may then start by itself.
  void prepare() {
    if (_prepared) return;
    _prepared = true;
    final open = ((web.Event _) {
      final context = _context ??= web.AudioContext();
      // Also after a phone call or a locked screen has closed it again.
      if (context.state != 'running') context.resume().toDart.ignore();
    }).toJS;
    for (final event in ['touchend', 'click', 'keydown']) {
      web.document.addEventListener(event, open,
          web.AddEventListenerOptions(capture: true, passive: true));
    }
  }

  Future<void> play(Uint8List bytes) async {
    prepare();
    final request = ++_request;
    _source?.stop();
    _source = null;
    final context = _context ??= web.AudioContext();
    if (context.state != 'running') {
      // Never answers while the browser still waits for a tap.
      await context.resume().toDart.timeout(const Duration(seconds: 2));
    }
    // Decoding takes the bytes away, and they may be played again.
    final buffer = await context
        .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
        .toDart;
    if (request != _request) return;
    final source = context.createBufferSource()
      ..buffer = buffer
      ..connect(context.destination);
    source.start();
    _source = source;
  }

  Future<void> stop() async {
    _request++;
    _source?.stop();
    _source = null;
  }

  /// The browser decides what it keeps, so nothing is downloaded ahead.
  bool get keepsFiles => false;

  Future<bool> has(String path) async => false;

  Future<Uint8List?> read(String path) async => null;

  Future<void> save(String path, Uint8List bytes) async {}

  Future<void> trim() async {}
}
