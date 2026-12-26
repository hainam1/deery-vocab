import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Detailed art that does not move.
///
/// A browser would draw every line of it again in each frame. Here it is drawn
/// once and kept as a picture. The phone apps draw it directly, as before.
///
/// The picture is taken again when [subject] or the size changes; [subject]
/// must therefore name everything the art depends on.
class StillPicture extends StatefulWidget {
  const StillPicture({
    super.key,
    required this.subject,
    this.mayBeLarge = false,
    required this.child,
  });

  final Object subject;

  /// For art as big as a page: checks the size first. It must not stand where
  /// a parent asks for intrinsic sizes.
  final bool mayBeLarge;
  final Widget child;

  @override
  State<StillPicture> createState() => _StillPictureState();
}

class _StillPictureState extends State<StillPicture> {
  /// Graphics chips of older phones refuse larger pictures.
  static const _largestSide = 4096;

  final _snapshot = SnapshotController(allowSnapshotting: true);

  @override
  void didUpdateWidget(StillPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subject != widget.subject) _snapshot.clear();
  }

  @override
  void dispose() {
    _snapshot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return RepaintBoundary(child: widget.child);
    final picture = SnapshotWidget(
      controller: _snapshot,
      autoresize: true,
      child: widget.child,
    );
    if (!widget.mayBeLarge) return picture;
    final density = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) => box.hasBoundedWidth &&
              box.hasBoundedHeight &&
              box.biggest.longestSide * density <= _largestSide
          ? picture
          : RepaintBoundary(child: widget.child),
    );
  }
}
