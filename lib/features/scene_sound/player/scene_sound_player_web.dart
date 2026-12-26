import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

import '../scene_sounds.dart';

/// Repeats one clip at a time without a gap. Nothing is created before the
/// first [play].
class SceneSoundPlayer {
  static const _fadeIn = .6;
  static const _fadeOut = .25;

  web.AudioContext? _context;

  /// The decoded clip heard last, so that coming back costs no download.
  ({String name, web.AudioBuffer buffer})? _kept;
  ({web.AudioBufferSourceNode source, web.GainNode gain})? _playing;

  /// Whether a clip is playing or on its way.
  bool _on = false;

  /// Clips still to be heard, with those that are fading out.
  int _sounding = 0;

  static const _taps = ['touchend', 'click', 'keydown'];

  /// Browsers allow sound only after a tap, and phones close it again after a
  /// call. The clip is already waiting then and starts by itself.
  late final JSFunction _onTap = ((web.Event _) {
    if (_on) _resume();
  }).toJS;

  web.AudioContext _open() {
    if (_context case final context?) return context;
    for (final event in _taps) {
      web.document.addEventListener(event, _onTap,
          web.AddEventListenerOptions(capture: true, passive: true));
    }
    return _context = web.AudioContext();
  }

  void _resume() {
    // Not only when it says it sleeps: it may be about to. This never answers
    // while the browser still waits for a tap.
    _context?.resume().toDart.ignore();
  }

  /// Loads [clip] and starts it, unless it is no longer [wanted] by then.
  Future<void> play(
    SceneClip clip, {
    required bool Function() wanted,
  }) async {
    _on = true;
    final context = _open();
    _resume();
    var buffer = _kept?.name == clip.name ? _kept!.buffer : null;
    if (buffer == null) {
      final file = await rootBundle.load('assets/sounds/${clip.name}.mp3');
      if (!wanted()) return;
      final bytes = Uint8List.fromList(Uint8List.sublistView(file));
      buffer = await context.decodeAudioData(bytes.buffer.toJS).toDart;
      if (!wanted()) return;
      _kept = (name: clip.name, buffer: buffer);
    }

    _silence();
    // The clock stands still until the browser allows sound, so the clip also
    // fades in when the tap comes later.
    final now = context.currentTime;
    final gain = context.createGain()..connect(context.destination);
    gain.gain
      ..value = 0
      ..setValueAtTime(0, now)
      ..linearRampToValueAtTime(sceneSoundVolume, now + _fadeIn);
    final period = clip.period ?? buffer.duration - 2 * sceneClipPadding;
    final source = context.createBufferSource()
      ..buffer = buffer
      ..loop = true
      ..loopStart = sceneClipPadding
      ..loopEnd = sceneClipPadding + period
      ..connect(gain);
    source.onended = ((web.Event _) {
      gain.disconnect();
      _sounding--;
      _rest();
    }).toJS;
    source.start(0, sceneClipPadding);
    _sounding++;
    _playing = (source: source, gain: gain);
  }

  void stop() {
    _on = false;
    _silence();
    _rest();
  }

  void _silence() {
    final playing = _playing;
    final context = _context;
    if (playing == null || context == null) return;
    _playing = null;
    if (context.state != 'running') {
      // Its clock stands still, so it would be heard later instead.
      playing.gain.disconnect();
      playing.source
        ..onended = null
        ..stop();
      _sounding--;
      return;
    }
    final now = context.currentTime;
    final volume = playing.gain.gain;
    final level = volume.value;
    volume
      ..cancelScheduledValues(now)
      ..setValueAtTime(level, now)
      ..linearRampToValueAtTime(0, now + _fadeOut);
    playing.source.stop(now + _fadeOut);
  }

  /// Lets the sound hardware sleep when there is nothing to hear.
  void _rest() {
    if (!_on && _sounding == 0) _context?.suspend().toDart.ignore();
  }

  Future<void> dispose() async {
    stop();
    for (final event in _taps) {
      web.document.removeEventListener(
          event, _onTap, web.EventListenerOptions(capture: true));
    }
    await _context?.close().toDart;
    _context = null;
    _kept = null;
  }
}
