import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../application/object_area.dart';
import '../../domain/entities/photo_note_snapshot.dart';
import '../../domain/entities/scan_models.dart';
import '../providers/library_provider.dart';

/// Lets the owner show where the object of a word really is in their photo.
class ObjectBoxEditorScreen extends ConsumerWidget {
  const ObjectBoxEditorScreen({
    required this.photoNoteId,
    required this.detectionId,
    super.key,
  });

  final String photoNoteId;
  final String detectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(libraryPhotoNoteSnapshotProvider(photoNoteId));
    final snapshot = loaded.valueOrNull;
    final detection = snapshot?.detections
        .where((item) => item.id == detectionId)
        .firstOrNull;
    final photo = snapshot == null
        ? null
        : ref.watch(
            libraryMediaBytesProvider(snapshot.mediaAsset.displayRelativePath),
          );
    final bytes = photo?.valueOrNull;
    final waiting = loaded.isLoading || (photo?.isLoading ?? false);
    return GraphPaperScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
              child: Row(
                children: [
                  const AppBackButton(),
                  Expanded(
                    child: Text(
                      tr('Sửa vị trí vật'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: snapshot != null && detection != null && bytes != null
                  ? _BoxEditor(
                      snapshot: snapshot,
                      detection: detection,
                      photo: bytes,
                    )
                  : Center(
                      child: waiting
                          ? const CircularProgressIndicator()
                          : Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                tr('Không mở được ảnh này để sửa.'),
                                key: const Key('object-box-unavailable'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoxEditor extends ConsumerStatefulWidget {
  const _BoxEditor({
    required this.snapshot,
    required this.detection,
    required this.photo,
  });

  final PhotoNoteSnapshot snapshot;
  final VocabDetection detection;
  final Uint8List photo;

  @override
  ConsumerState<_BoxEditor> createState() => _BoxEditorState();
}

class _BoxEditorState extends ConsumerState<_BoxEditor> {
  late final Rect _saved =
      widget.snapshot.objectArea(widget.detection)?.box.rect ??
          const Rect.fromLTWH(.3, .3, .4, .4);
  late Rect _box = _saved;

  /// Changes the box for a finger now at a point of the photo.
  Rect Function(Offset point)? _drag;
  bool _saving = false;

  bool get _corrected =>
      widget.snapshot
          .latestAnnotation(widget.detection.id)
          ?.correctedBoundingBox !=
      null;

  Future<void> _save(Rect? box) async {
    setState(() => _saving = true);
    final userId = widget.snapshot.photoNote.userId;
    final photoNoteId = widget.snapshot.photoNote.id;
    try {
      final repository =
          await ref.read(vocabCorrectionRepositoryProvider.future);
      await repository.saveCorrectedObjectBox(
        userId: userId,
        detectionId: widget.detection.id,
        box: box == null ? null : normalizedBoxFromRect(box),
        correctedAt: DateTime.now().toUtc(),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showTopNotification(
        context,
        SnackBar(content: Text(tr('Chưa lưu được vị trí. Hãy thử lại.'))),
      );
      return;
    }
    if (!mounted) return;
    ref.invalidate(libraryPhotoNoteSnapshotProvider(photoNoteId));
    showTopNotification(
      context,
      SnackBar(
        content: Text(
          box == null
              ? tr('Đã dùng lại vị trí máy tìm được.')
              : tr('Đã lưu vị trí mới.'),
        ),
      ),
    );
    context.canPop() ? context.pop() : context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.snapshot.mediaAsset;
    final word =
        widget.snapshot.latestAnnotation(widget.detection.id)?.correctedWord ??
            widget.detection.wordRaw;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                word,
                style: const TextStyle(
                  color: AppColors.blueText,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tr('Kéo khung cho vừa sát vật. Kéo góc để đổi cỡ, hoặc kéo '
                    'ngoài khung để vẽ khung mới.'),
                style: const TextStyle(color: AppColors.mutedInk),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: media.width / media.height,
                    child: _photo(word),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              StickerButton(
                key: const Key('object-box-save'),
                label: tr('Lưu vị trí'),
                icon: const Icon(Icons.check_rounded, size: 20),
                surfaceColor: AppColors.duoGreen,
                minHeight: 50,
                fontSize: 15,
                onPressed: _saving || _box == _saved ? null : () => _save(_box),
              ),
              if (_corrected) ...[
                const SizedBox(height: 10),
                StickerButton(
                  key: const Key('object-box-reset'),
                  label: tr('Dùng lại vị trí máy tìm được'),
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  minHeight: 44,
                  fontSize: 13,
                  onPressed: _saving ? null : () => _save(null),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _photo(String word) => LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          Offset normalized(Offset point) => Offset(
                (point.dx / size.width).clamp(0.0, 1.0),
                (point.dy / size.height).clamp(0.0, 1.0),
              );
          return GestureDetector(
            key: const Key('object-box-photo'),
            // A grabbed corner is the one under the finger, not where the
            // finger was once the drag was recognised.
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: _saving
                ? null
                : (details) =>
                    _drag = dragObjectBox(_box, details.localPosition, size),
            onPanUpdate: (details) {
              final drag = _drag;
              if (drag == null) return;
              setState(() => _box = drag(normalized(details.localPosition)));
            },
            onPanEnd: (_) => _drag = null,
            onPanCancel: () => _drag = null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(
                  widget.photo,
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  semanticLabel: tr('Ảnh có khung quanh {0}', [word]),
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: AppColors.paleGold),
                ),
                CustomPaint(painter: _BoxPainter(_box)),
              ],
            ),
          );
        },
      );
}

/// A side of the box never gets shorter than this share of the photo.
const _minSide = .02;

/// How far from a corner, in pixels, a finger still takes hold of it.
const _cornerReach = 30.0;

/// What a drag that starts at [start] (in pixels of a photo shown at [size])
/// does to [box]: a corner resizes it, the inside moves it, and anywhere else
/// draws a new one. The returned function takes points from 0 to 1.
@visibleForTesting
Rect Function(Offset point) dragObjectBox(Rect box, Offset start, Size size) {
  final shown = Rect.fromLTRB(
    box.left * size.width,
    box.top * size.height,
    box.right * size.width,
    box.bottom * size.height,
  );
  final from = Offset(start.dx / size.width, start.dy / size.height);

  // The middle of a small box still moves it, however close the corners are.
  final middle = Rect.fromCenter(
    center: shown.center,
    width: shown.width / 2,
    height: shown.height / 2,
  );
  if (!middle.contains(start)) {
    final corners = [
      (shown.topLeft, box.bottomRight, box.topLeft),
      (shown.topRight, box.bottomLeft, box.topRight),
      (shown.bottomLeft, box.topRight, box.bottomLeft),
      (shown.bottomRight, box.topLeft, box.bottomRight),
    ]..sort((a, b) => (a.$1 - start)
        .distanceSquared
        .compareTo((b.$1 - start).distanceSquared));
    final (shownCorner, opposite, corner) = corners.first;
    if ((shownCorner - start).distance <= _cornerReach) {
      final grip = corner - from;
      return (point) => _boxBetween(opposite, point + grip);
    }
  }
  if (shown.contains(start)) {
    return (point) {
      final moved = box.shift(point - from);
      return Rect.fromLTWH(
        moved.left.clamp(0.0, math.max(0.0, 1 - box.width)),
        moved.top.clamp(0.0, math.max(0.0, 1 - box.height)),
        box.width,
        box.height,
      );
    };
  }
  return (point) => _boxBetween(from, point);
}

/// The box from [fixed] to [point], inside the photo and never too thin.
Rect _boxBetween(Offset fixed, Offset point) {
  (double, double) side(double fixed, double point) {
    var from = math.min(fixed, point).clamp(0.0, 1.0);
    var to = math.max(fixed, point).clamp(0.0, 1.0);
    if (to - from < _minSide) {
      if (point < fixed) {
        from = math.max(0, to - _minSide);
        to = from + _minSide;
      } else {
        to = math.min(1, from + _minSide);
        from = to - _minSide;
      }
    }
    return (from, to);
  }

  final (left, right) = side(fixed.dx, point.dx);
  final (top, bottom) = side(fixed.dy, point.dy);
  return Rect.fromLTRB(left, top, right, bottom);
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter(this.box);

  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      box.left * size.width,
      box.top * size.height,
      box.right * size.width,
      box.bottom * size.height,
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(rect),
      Paint()..color = AppColors.ink.withValues(alpha: .45),
    );
    final line = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRect(
        rect,
        line
          ..color = AppColors.ink
          ..strokeWidth = 5,
      )
      ..drawRect(
        rect,
        line
          ..color = AppColors.yellow
          ..strokeWidth = 2.5,
      );
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas
        ..drawCircle(corner, 9, Paint()..color = AppColors.ink)
        ..drawCircle(corner, 6.5, Paint()..color = AppColors.yellow);
    }
  }

  @override
  bool shouldRepaint(_BoxPainter oldDelegate) => oldDelegate.box != box;
}
