import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../widgets/sticker_button.dart';
import '../widgets/top_notification.dart';

/// A story picture: 360×640 on screen, 1080×1920 when shared.
const storySize = Size(360, 640);
const _sharedPixelRatio = 3.0;

/// Hands a finished picture to the phone or the browser.
typedef PictureSharer = Future<void> Function(
  Uint8List png, {
  required String fileName,
  required String text,
});

Future<void> _shareWithSystem(
  Uint8List png, {
  required String fileName,
  required String text,
}) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: fileName)],
        fileNameOverrides: [fileName],
        text: text,
      ),
    );

/// Draws what [boundary] shows as a PNG.
Future<Uint8List> capturePicture(GlobalKey boundary) async {
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await render.toImage(pixelRatio: _sharedPixelRatio);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Fits [child] into the space it gets while keeping its own [size], so the
/// shared picture is the same on every screen.
class SharePicture extends StatelessWidget {
  const SharePicture({
    super.key,
    required this.boundary,
    required this.child,
    this.size = storySize,
  });

  final GlobalKey boundary;
  final Widget child;
  final Size size;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: size.aspectRatio,
        child: FittedBox(
          child: MediaQuery.withNoTextScaling(
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox.fromSize(size: size, child: child),
            ),
          ),
        ),
      );
}

/// The buttons under a [SharePicture]. Nothing leaves the device before one of
/// them is pressed.
class ShareButtons extends StatefulWidget {
  const ShareButtons({
    super.key,
    required this.boundary,
    required this.fileName,
    required this.text,
    this.link,
    this.sharer = _shareWithSystem,
  });

  final GlobalKey boundary;
  final String fileName;
  final String text;
  final String? link;

  @visibleForTesting
  final PictureSharer sharer;

  @override
  State<ShareButtons> createState() => _ShareButtonsState();
}

class _ShareButtonsState extends State<ShareButtons> {
  bool _busy = false;

  String get _message => [widget.text, widget.link].nonNulls.join('\n');

  void _notify(String message) =>
      showTopNotification(context, SnackBar(content: Text(message)));

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final png = await capturePicture(widget.boundary);
      await widget.sharer(png, fileName: widget.fileName, text: _message);
    } catch (error) {
      debugPrint('Sharing a picture failed: $error');
      if (mounted) _notify(tr('Chưa chia sẻ được ảnh. Hãy thử lại.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _message));
    if (mounted) _notify(tr('Đã chép link. Dán vào Zalo hay Messenger nhé!'));
  }

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: StickerButton(
              key: const Key('share-picture'),
              label: _busy ? tr('Đang tạo ảnh…') : tr('Chia sẻ ảnh'),
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              surfaceColor: AppColors.duoGreen,
              minHeight: 50,
              fontSize: 15,
              expand: true,
              onPressed: _busy ? null : _share,
            ),
          ),
          if (widget.link != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: StickerButton(
                key: const Key('share-copy-link'),
                label: tr('Chép link'),
                icon: const Icon(Icons.link_rounded, size: 20),
                surfaceColor: AppColors.yellow,
                minHeight: 50,
                fontSize: 15,
                expand: true,
                onPressed: _copy,
              ),
            ),
          ],
        ],
      );
}

/// The app's name at the foot of every shared picture.
class ShareSignature extends StatelessWidget {
  const ShareSignature({super.key, required this.invitation});

  final String invitation;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 2.2),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'Deery Vocab',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              TextSpan(text: '  ·  $invitation'),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.ink,
            fontFamily: 'Nunito',
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}
