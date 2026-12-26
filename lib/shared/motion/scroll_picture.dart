import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'ambient_motion.dart';

/// Slides [child] as one ready picture while the page scrolls.
///
/// A browser draws every line and letter again for each step of a scroll. A
/// card inside this widget is drawn once when the scroll starts and is live
/// again as soon as it stops. The phone apps draw as before.
///
/// Needs an [AmbientMotionScope] above. Inside another [ScrollPicture] it does
/// nothing, so small art can bring its own.
class ScrollPicture extends StatelessWidget {
  const ScrollPicture({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb ||
        context.getInheritedWidgetOfExactType<_InsidePicture>() != null) {
      return child;
    }
    return _InsidePicture(child: _ScrollPicture(child: child));
  }
}

class _InsidePicture extends InheritedWidget {
  const _InsidePicture({required super.child});

  @override
  bool updateShouldNotify(_InsidePicture oldWidget) => false;
}

class _ScrollPicture extends StatefulWidget {
  const _ScrollPicture({required this.child});

  final Widget child;

  @override
  State<_ScrollPicture> createState() => _ScrollPictureState();
}

class _ScrollPictureState extends State<_ScrollPicture>
    implements ScrollRestingArt {
  /// Graphics chips of older phones refuse larger pictures.
  static const _largestSide = 4096;

  /// Safari runs the JavaScript build, which draws a picture without the help
  /// of the graphics chip. A tall one would cost more than it saves.
  static const _largestArea = kIsWasm ? 16000000 : 800000;

  /// The first picture makes the browser prepare its drawing programs, which
  /// takes longer than all later ones. One is taken before anybody scrolls.
  static var _isPrepared = false;
  Timer? _prepare;

  final _snapshot = SnapshotController();

  @override
  void initState() {
    super.initState();
    AmbientClock.instance.addScrollArt(this);
    if (_isPrepared) return;
    _isPrepared = true;
    _prepare = Timer(const Duration(milliseconds: 900), () {
      if (!onScroll()) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !AmbientClock.instance.isScrolling) onScrollEnd();
      });
    });
  }

  @override
  void dispose() {
    _prepare?.cancel();
    AmbientClock.instance.removeScrollArt(this);
    _snapshot.dispose();
    super.dispose();
  }

  @override
  bool onScroll() {
    // A little early, so a card is ready when it slides in.
    if (_snapshot.allowSnapshotting || !isOnScreen(context, margin: 240)) {
      return false;
    }
    final size = context.size! * View.of(context).devicePixelRatio;
    if (size.longestSide > _largestSide ||
        size.width * size.height > _largestArea) {
      return false;
    }
    return _snapshot.allowSnapshotting = true;
  }

  @override
  void onScrollEnd() => _snapshot.allowSnapshotting = false;

  @override
  Widget build(BuildContext context) => _ShadowRoom(
        child: RepaintBoundary(
          child: SnapshotWidget(
            controller: _snapshot,
            autoresize: true,
            mode: SnapshotMode.permissive,
            child: Padding(
              padding: const EdgeInsets.only(
                right: _RenderShadowRoom.room,
                bottom: _RenderShadowRoom.room,
              ),
              child: widget.child,
            ),
          ),
        ),
      );
}

/// A picture ends at the edge of its box, but the ink shadow of a card falls
/// outside. The child gets [_RenderShadowRoom.room] more to the right and
/// below, and the page around it does not notice.
class _ShadowRoom extends SingleChildRenderObjectWidget {
  const _ShadowRoom({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShadowRoom();
}

class _RenderShadowRoom extends RenderProxyBox {
  static const room = 8.0;

  BoxConstraints _roomy(BoxConstraints box) => BoxConstraints(
        minWidth: box.minWidth + room,
        maxWidth: box.maxWidth + room,
        minHeight: box.minHeight + room,
        maxHeight: box.maxHeight + room,
      );

  Size _outer(Size size) => Size(size.width - room, size.height - room);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_outer(child!.getDryLayout(_roomy(constraints))));

  @override
  void performLayout() {
    child!.layout(_roomy(constraints), parentUsesSize: true);
    size = constraints.constrain(_outer(child!.size));
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height + room) - room;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height + room) - room;

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width + room) - room;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width + room) - room;
}
