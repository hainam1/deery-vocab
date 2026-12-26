import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// One slow clock for every decoration that never stops moving.
///
/// A browser draws the whole screen again for each frame, even when only a tiny
/// flame has moved, and a running [Ticker] asks for a frame at every refresh.
/// Sharing one timer keeps all decorations in the same few frames. The clock
/// also rests while a finger scrolls, so scrolling gets the whole phone.
class AmbientClock {
  AmbientClock._();

  static final instance = AmbientClock._();

  static const framesPerSecond = kIsWeb ? 20 : 30;
  static const _step = 1 / framesPerSecond;
  static const _restAfterScroll = Duration(milliseconds: 220);

  final _listeners = <ValueChanged<double>>{};
  Timer? _timer;
  Timer? _rest;

  void _add(ValueChanged<double> listener) {
    _listeners.add(listener);
    _timer ??= Timer.periodic(
      const Duration(microseconds: 1000000 ~/ framesPerSecond),
      (_) => _tick(),
    );
  }

  void _remove(ValueChanged<double> listener) {
    if (!_listeners.remove(listener) || _listeners.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
    if (_scrollArt.isEmpty) {
      _rest?.cancel();
      _rest = null;
    }
  }

  void _tick() {
    if (_rest != null || !SchedulerBinding.instance.framesEnabled) return;
    for (final listener in _listeners.toList()) {
      listener(_step);
    }
  }

  final _scrollArt = <ScrollRestingArt>{};

  bool get isScrolling => _rest != null;

  void addScrollArt(ScrollRestingArt art) => _scrollArt.add(art);
  void removeScrollArt(ScrollRestingArt art) => _scrollArt.remove(art);

  void _onScroll() {
    if (_timer == null && _scrollArt.isEmpty) return;
    _rest?.cancel();
    _rest = Timer(_restAfterScroll, _onScrollEnd);
    // One at a time: taking all pictures in one frame would be a jolt itself.
    for (final art in _scrollArt) {
      if (art.onScroll()) break;
    }
  }

  void _onScrollEnd() {
    _rest = null;
    for (final art in _scrollArt) {
      art.onScrollEnd();
    }
  }
}

/// Art that wants to know when the page scrolls, see `ScrollPicture`.
abstract interface class ScrollRestingArt {
  /// Whether it did costly work, so that others wait for the next step.
  bool onScroll();
  void onScrollEnd();
}

/// Whether any part of [context] is in the window, or at most [margin] away.
bool isOnScreen(BuildContext context, {double margin = 0}) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return false;
  final view = View.of(context);
  final screen = Offset.zero & view.physicalSize / view.devicePixelRatio;
  return MatrixUtils.transformRect(
          box.getTransformTo(null), Offset.zero & box.size)
      .overlaps(screen.inflate(margin));
}

/// Put once above the pages. Decorations below it rest while anything scrolls.
class AmbientMotionScope extends StatelessWidget {
  const AmbientMotionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          if (scroll is ScrollStartNotification ||
              scroll is ScrollUpdateNotification) {
            AmbientClock.instance._onScroll();
          }
          return false;
        },
        child: child,
      );
}

/// Moves a decoration with the [AmbientClock]. It stands still with reduced
/// motion, on a covered page and while it is scrolled out of view.
mixin AmbientMotion<T extends StatefulWidget> on State<T> {
  bool _moving = false;

  /// Whether the clock is on, even if it rests for a moment.
  bool get isAmbientMoving => _moving;

  /// Override to stop for other reasons, then call [syncAmbientMotion].
  bool get wantsAmbientMotion => true;

  /// Called with the seconds that passed.
  void onAmbientTick(double seconds);

  /// Called when motion is switched off, to go back to a resting picture.
  void onAmbientStop() {}

  @protected
  void syncAmbientMotion() {
    final move = wantsAmbientMotion &&
        TickerMode.of(context) &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (move == _moving) return;
    _moving = move;
    if (move) {
      AmbientClock.instance._add(_onTick);
    } else {
      AmbientClock.instance._remove(_onTick);
      onAmbientStop();
    }
  }

  void _onTick(double seconds) {
    if (_moving && isOnScreen(context)) onAmbientTick(seconds);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncAmbientMotion();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncAmbientMotion();
  }

  @override
  void dispose() {
    AmbientClock.instance._remove(_onTick);
    super.dispose();
  }
}
