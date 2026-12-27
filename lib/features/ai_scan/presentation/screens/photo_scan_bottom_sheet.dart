import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show debugPrint, debugPrintStack, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../../../core/constants/app_colors.dart';
import '../../../../core/entitlements/entitlement_provider.dart';
import '../../../../core/services/gemini_vision_service.dart';
import '../../../../shared/widgets/ink_select.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../first_steps/first_steps_provider.dart';
import '../../../first_steps/sample_photos.dart';
import '../../../my_words/word_topics.dart' show wordTopicIcon;
import '../../data/datasources/scan_result_local_datasource.dart';
import '../../data/services/scan_image_compressor.dart';
import '../../data/services/scan_image_picker.dart';
import '../../data/services/scan_image_storage.dart';
import '../../domain/scan_topic.dart';
import '../controllers/scan_flow_controller.dart';
import '../label_visual_style.dart';
import '../providers/scan_provider.dart';
import '../widgets/camera_capture_view.dart';
import '../widgets/neo_scan_decorations.dart';
import '../widgets/note_template_selector.dart';
import '../widgets/scan_paper_background.dart';
import '../widgets/scan_quota_label.dart';
import '../widgets/scan_loading_overlay.dart';
import '../widgets/vocab_canvas_overlay.dart';
import '../../../../core/i18n/tr.dart';

typedef WebCameraCaptureBuilder = Widget Function(BuildContext context);

enum _LabelField { word, phonetic, meaning }

Widget _buildDefaultWebCameraCaptureView(BuildContext context) {
  return const CameraCaptureView();
}

class PhotoScanBottomSheet extends ConsumerStatefulWidget {
  const PhotoScanBottomSheet({
    super.key,
    this.debugIsWebOverride,
    this.webCameraCaptureBuilder = _buildDefaultWebCameraCaptureView,
  });

  final bool? debugIsWebOverride;
  final WebCameraCaptureBuilder webCameraCaptureBuilder;

  /// Static helper to open as a standard modal bottom sheet
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const PhotoScanBottomSheet(),
    );
  }

  @override
  ConsumerState<PhotoScanBottomSheet> createState() =>
      _PhotoScanBottomSheetState();
}

class _PhotoScanBottomSheetState extends ConsumerState<PhotoScanBottomSheet> {
  Uint8List? _previewBytes;
  double? _imageAspectRatio;
  ScanResultRecord? _scanRecord;

  /// What to look for in the next photo; null leaves it to the scan.
  ScanTopic? _topic;

  /// What [_scanRecord] was scanned for, and where its photo came from.
  ScanTopic? _scannedTopic;
  ScanImageSource _scannedSource = ScanImageSource.gallery;
  bool _isProcessing = false;
  bool _showLabels = true;
  bool _showWord = true;
  bool _showPhonetic = true;
  bool _showMeaning = true;
  bool _hasExplicitLabelSelection = false;
  String _processingStatus = tr('Đang chuẩn bị ảnh...');
  NoteLabelTemplate _selectedTemplate = NoteLabelTemplate.standard;
  LabelVisualStyle _customLabelStyle = LabelVisualStyle.customDefault;

  LabelVisualStyle get _selectedLabelStyle => switch (_selectedTemplate) {
        NoteLabelTemplate.standard => LabelVisualStyle.standard,
        NoteLabelTemplate.minimal => LabelVisualStyle.minimal,
        NoteLabelTemplate.custom =>
          ref.read(entitlementProvider).can(AppCapability.aiScanAdvanced)
              ? _customLabelStyle
              : LabelVisualStyle.standard,
      };

  Future<void> _updateImageDimensions(Uint8List bytes) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
      if (image.width > 0 && image.height > 0 && mounted) {
        final aspectRatio = image.width / image.height;
        setState(() {
          _imageAspectRatio = aspectRatio;
        });
      }
    } on Object {
      // The preview can still use Image.memory when metadata decoding fails.
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  Future<void> _pickAndScan(
    ScanImageSource source, {
    Future<PickedScanImage?> Function()? pickOverride,
  }) async {
    if (_isProcessing) return;

    setState(() {
      _previewBytes = null;
      _imageAspectRatio = null;
      _scanRecord = null;
      _showLabels = true;
      _showWord = true;
      _showPhonetic = true;
      _showMeaning = true;
      _hasExplicitLabelSelection = false;
      _processingStatus = tr('Đang chuẩn bị ảnh...');
    });

    final PickedScanImage? pickedImage;
    try {
      pickedImage = pickOverride == null
          ? await ref.read(scanImagePickerProvider).pick(source)
          : await pickOverride();
    } catch (error, stackTrace) {
      await _handlePreparationError(
        stage: 'pick',
        error: error,
        stackTrace: stackTrace,
        fallbackMessage: source == ScanImageSource.camera
            ? tr('Không thể mở camera. Vui lòng kiểm tra quyền truy cập.')
            : tr('Không thể chọn ảnh. Vui lòng thử lại.'),
      );
      return;
    }
    if (pickedImage == null || !mounted) return;
    final selectedImage = pickedImage;

    setState(() {
      _previewBytes = selectedImage.bytes;
      _isProcessing = true;
      _processingStatus = tr('Đang nén ảnh...');
    });

    try {
      final Uint8List compressedBytes;
      try {
        compressedBytes = await ref
            .read(scanImageCompressorProvider)
            .compress(selectedImage.bytes);
      } catch (error, stackTrace) {
        await _handlePreparationError(
          stage: 'compress',
          error: error,
          stackTrace: stackTrace,
          fallbackMessage: tr('Không thể xử lý ảnh đã chọn. Vui lòng thử lại.'),
        );
        return;
      }
      if (!mounted) return;

      unawaited(_updateImageDimensions(compressedBytes));

      setState(() {
        _previewBytes = compressedBytes;
        _processingStatus = tr('Đang nhận diện từ vựng...');
      });

      await _storeAndScan(compressedBytes, source, _topic);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  /// A failed scan leaves the result that is shown as it is.
  Future<void> _storeAndScan(
    Uint8List compressedBytes,
    ScanImageSource source,
    ScanTopic? topic,
  ) async {
    final storage = ref.read(scanImageStorageProvider);
    final String localPath;
    try {
      localPath = await storage.saveImage(compressedBytes);
    } catch (error, stackTrace) {
      await _handlePreparationError(
        stage: 'store',
        error: error,
        stackTrace: stackTrace,
        fallbackMessage: tr('Không thể lưu ảnh đã chọn. Vui lòng thử lại.'),
      );
      return;
    }
    var committed = false;
    try {
      if (!mounted) return;

      final record = await ScanFlowController.scan(
        context,
        ref,
        localPath: localPath,
        imageBytes: compressedBytes,
        captureSource: source,
        templateId: _selectedTemplate.name,
        topic: topic,
      );
      committed = record != null;
      if (!mounted || record == null) return;

      setState(() {
        _scanRecord = record;
        _scannedTopic = topic;
        _scannedSource = source;
      });
      if (_learnablePhotoId case final photoNoteId?) {
        unawaited(
            ref.read(firstStepsProvider.notifier).photoScanned(photoNoteId));
      }
    } finally {
      if (!committed) {
        _scheduleFailedScanCleanup(storage, localPath);
      }
    }
  }

  /// Scans the shown photo again for another topic. Its file is saved anew, so
  /// that each entry of the album keeps its own when the other is deleted.
  Future<void> _rescan() async {
    final bytes = _previewBytes;
    if (_isProcessing || bytes == null) return;
    final topic = _topic;
    setState(() {
      _isProcessing = true;
      _processingStatus = tr('Đang nhận diện từ vựng...');
    });
    try {
      await _storeAndScan(bytes, _scannedSource, topic);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// The scan told what its words are about, and none is of the chosen topic.
  bool get _missedTopic {
    final wanted = _scannedTopic?.wordTopics;
    final found = {
      for (final word in _scanRecord?.result.words ?? const <VocabDetection>[])
        if (word.topic case final topic?) topic,
    };
    return wanted != null &&
        found.isNotEmpty &&
        found.intersection(wanted).isEmpty;
  }

  void _scheduleFailedScanCleanup(
    ScanImageStorage storage,
    String localPath,
  ) {
    unawaited(() async {
      try {
        await storage.delete(localPath);
      } catch (error, stackTrace) {
        debugPrint(
          'AI scan cleanup failed (${error.runtimeType}).',
        );
        debugPrintStack(
          label: 'AI scan cleanup stack trace',
          stackTrace: stackTrace,
        );
      }
    }());
  }

  Future<void> _handlePreparationError({
    required String stage,
    required Object error,
    required StackTrace stackTrace,
    required String fallbackMessage,
  }) async {
    debugPrint('AI scan failed during $stage: $error');
    debugPrintStack(
      label: 'AI scan $stage stack trace',
      stackTrace: stackTrace,
    );
    if (!mounted) return;

    final message = switch (error) {
      ScanImagePickerException() => error.message,
      ScanImagePreparationException() => error.message,
      ScanImageStorageException() => error.message,
      _ => fallbackMessage,
    };
    await _showPreparationError(message);
  }

  Future<PickedScanImage?> _captureWithWebCamera() async {
    // Above the app frame, so the chat bubble and menu do not cover it.
    final image = await Navigator.of(context, rootNavigator: true).push<XFile>(
      MaterialPageRoute<XFile>(
        fullscreenDialog: true,
        builder: widget.webCameraCaptureBuilder,
      ),
    );
    if (image == null || !mounted) return null;

    return PickedScanImage(
      bytes: await image.readAsBytes(),
      name: image.name,
    );
  }

  Future<void> _captureAndScan() {
    final useWebCamera = widget.debugIsWebOverride ?? kIsWeb;
    if (useWebCamera) {
      return _pickAndScan(
        ScanImageSource.camera,
        pickOverride: _captureWithWebCamera,
      );
    }

    return _pickAndScan(ScanImageSource.camera);
  }

  Future<void> _scanSample(SamplePhoto photo) => _pickAndScan(
        ScanImageSource.gallery,
        pickOverride: () async {
          final data = await DefaultAssetBundle.of(context).load(photo.asset);
          return PickedScanImage(
            bytes: Uint8List.sublistView(data),
            name: '${photo.name}.jpg',
          );
        },
      );

  /// The shown photo when it is in the album and has words.
  String? get _learnablePhotoId {
    final record = _scanRecord;
    return record == null || record.result.detectedVocabulary.isEmpty
        ? null
        : record.normalizedPhotoNoteId;
  }

  /// Closes the sheet first, so leaving the cards does not end up in it again.
  void _learnWords(String photoNoteId) {
    final router = GoRouter.of(context);
    if (router.canPop()) router.pop();
    router.push('/flashcards?photo=$photoNoteId');
  }

  void _setAllLabelsVisible() {
    setState(() {
      _showLabels = true;
      _showWord = true;
      _showPhonetic = true;
      _showMeaning = true;
      _hasExplicitLabelSelection = false;
    });
  }

  void _hideAllLabels() {
    setState(() {
      _showLabels = false;
      _showWord = false;
      _showPhonetic = false;
      _showMeaning = false;
      _hasExplicitLabelSelection = false;
    });
  }

  void _toggleLabelField(_LabelField field) {
    setState(() {
      // The first field selection switches from the default all-fields view
      // to an explicit filter. Later taps add/remove individual fields.
      if (!_hasExplicitLabelSelection || !_showLabels) {
        _showWord = field == _LabelField.word;
        _showPhonetic = field == _LabelField.phonetic;
        _showMeaning = field == _LabelField.meaning;
        _showLabels = true;
        _hasExplicitLabelSelection = true;
        return;
      }

      switch (field) {
        case _LabelField.word:
          _showWord = !_showWord;
        case _LabelField.phonetic:
          _showPhonetic = !_showPhonetic;
        case _LabelField.meaning:
          _showMeaning = !_showMeaning;
      }

      final hasVisibleField = _showWord || _showPhonetic || _showMeaning;
      _showLabels = hasVisibleField;
      _hasExplicitLabelSelection = hasVisibleField;
    });
  }

  void _toggleWord() {
    _toggleLabelField(_LabelField.word);
  }

  void _togglePhonetic() {
    _toggleLabelField(_LabelField.phonetic);
  }

  void _toggleMeaning() {
    _toggleLabelField(_LabelField.meaning);
  }

  Future<void> _showPreparationError(String message) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.softWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.ink, width: 2.8),
        ),
        title: Text(tr('Không thể chuẩn bị ảnh')),
        content: Text(message),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.yellow,
              foregroundColor: AppColors.ink,
              minimumSize: const Size(96, 48),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('Đóng')),
          ),
        ],
      ),
    );
  }

  void _openFullscreenZoom(
    BuildContext context,
    Uint8List bytes,
    List<VocabDetection> words,
    List<VocabDetection> sceneWords,
    double aspectRatio,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: AspectRatio(
                  aspectRatio: aspectRatio,
                  child: words.isNotEmpty
                      ? VocabCanvasOverlay(
                          imageProvider: MemoryImage(bytes),
                          words: words,
                          sceneWords: sceneWords,
                          visualStyle: _selectedLabelStyle,
                          showLabels: _showLabels,
                          showWord: _showWord,
                          showPhonetic: _showPhonetic,
                          showMeaning: _showMeaning,
                        )
                      : Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                        ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  tooltip: tr('Đóng'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreviewWidget() {
    final bytes = _previewBytes;
    if (bytes == null) return const SizedBox.shrink();

    final aspectRatio = _imageAspectRatio ?? (4 / 3);
    final words = _scanRecord?.result.detectedVocabulary ?? [];
    final sceneWords = _scanRecord?.result.placementContext ?? words;
    final isDone = _scanRecord != null && !_isProcessing;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: EdgeInsets.only(bottom: isDone ? 10 : 14),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.36,
          ),
          decoration: BoxDecoration(
            color: AppColors.softWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.ink,
              width: 2.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.ink,
                offset: Offset(2.0, 2.0),
                blurRadius: 0,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Dynamic aspect ratio image / canvas overlay
                AspectRatio(
                  aspectRatio: aspectRatio,
                  child: words.isNotEmpty
                      ? VocabCanvasOverlay(
                          key: const Key('scan-image-preview'),
                          imageProvider: MemoryImage(bytes),
                          words: words,
                          sceneWords: sceneWords,
                          visualStyle: _selectedLabelStyle,
                          showLabels: _showLabels,
                          showWord: _showWord,
                          showPhonetic: _showPhonetic,
                          showMeaning: _showMeaning,
                        )
                      : Image.memory(
                          bytes,
                          key: const Key('scan-image-preview'),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                ),

                // Zoom In / Fullscreen Button on Top-Right Corner
                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: const Color(0x99000000),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const Key('zoom-image-button'),
                      customBorder: const CircleBorder(),
                      onTap: () => _openFullscreenZoom(
                        context,
                        bytes,
                        words,
                        sceneWords,
                        aspectRatio,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(14),
                        child: Icon(
                          Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 4 Action Buttons underneath when scan is DONE!
        if (isDone) ...[
          _buildScanControlBar(),
          const SizedBox(height: 12),
          if (_learnablePhotoId case final photoNoteId?) ...[
            StickerButton(
              key: const Key('scan-learn-words'),
              label: tr('Học ngay các từ này'),
              icon: const Icon(Icons.style_rounded, size: 22),
              surfaceColor: AppColors.duoGreen,
              minHeight: 52,
              fontSize: 16,
              expand: true,
              onPressed: () => _learnWords(photoNoteId),
            ),
            const SizedBox(height: 14),
          ],
          if (_missedTopic) ...[
            Text(
              tr('Không thấy gì thuộc chủ đề "{0}", nên Deery quét những vật rõ nhất.',
                  [_scannedTopic!.label]),
              key: const Key('scan-topic-missed'),
              textAlign: TextAlign.center,
              style: _noteStyle,
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  static const _noteStyle = TextStyle(
    fontFamily: 'Nunito',
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: AppColors.mutedInk,
  );

  /// One line: the list opens on a tap. Another topic than the one of the shown
  /// photo offers to scan that photo again.
  Widget _buildTopicChoice() {
    final value = _topic?.label ?? tr('Tự động');
    final canRescan =
        _scanRecord != null && _previewBytes != null && _topic != _scannedTopic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkTapBox(
          tapKey: const Key('scan-topic-field'),
          semanticLabel: '${tr('Chủ đề')}, $value',
          radius: 10,
          elevation: 0,
          minHeight: 48,
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          onTap: _isProcessing ? null : _chooseTopic,
          child: Row(
            children: [
              Text(
                tr('Chủ đề'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
            ],
          ),
        ),
        if (canRescan) ...[
          const SizedBox(height: 12),
          StickerButton(
            key: const Key('rescan-topic-button'),
            label: tr('Quét lại ảnh này'),
            icon: const Icon(Icons.refresh_rounded, size: 22),
            minHeight: 48,
            fontSize: 15,
            expand: true,
            surfaceColor: AppColors.softWhite,
            onPressed: _isProcessing ? null : _rescan,
          ),
          const SizedBox(height: 8),
          Text(
            tr('Tính thêm 1 lượt. Album giữ cả hai kết quả.'),
            textAlign: TextAlign.center,
            style: _noteStyle,
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _chooseTopic() async {
    final picked = await showInkPicker<String>(
      context,
      title: tr('Bạn muốn học từ về gì?'),
      selected: _topic?.name ?? '',
      keyPrefix: 'scan-topic',
      options: [
        InkOption(
          value: '',
          label: tr('Tự động'),
          icon: Icons.auto_awesome_rounded,
          key: const Key('scan-topic-auto'),
        ),
        for (final topic in ScanTopic.values)
          InkOption(
            value: topic.name,
            label: topic.label,
            icon: topic == ScanTopic.vehicle
                ? Icons.two_wheeler_rounded
                : wordTopicIcon(topic.name),
            key: Key('scan-topic-${topic.name}'),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _topic = ScanTopic.values.asNameMap()[picked]);
  }

  Widget _buildScanControlBar() {
    return Container(
      key: const Key('scan-result-control-bar'),
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ink, width: 2.4),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(2.0, 2.0),
            blurRadius: 0,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          // Button 1: ẨN / HIỆN LABEL
          Expanded(
            child: _buildControlButton(
              buttonKey: const Key('toggle-labels-button'),
              label: _showLabels ? tr('ẨN LABEL') : tr('HIỆN LABEL'),
              activeColor: const Color(0xFFFDE047),
              isActive: !_showLabels,
              onTap: () {
                if (_showLabels) {
                  _hideAllLabels();
                } else {
                  _setAllLabelsVisible();
                }
              },
            ),
          ),
          _buildControlDivider(),

          // Button 2: TỪ VỰNG
          Expanded(
            child: _buildControlButton(
              buttonKey: const Key('toggle-word-button'),
              label: tr('TỪ VỰNG'),
              activeColor: const Color(0xFFBBF7D0),
              isActive: _hasExplicitLabelSelection && _showLabels && _showWord,
              onTap: _toggleWord,
            ),
          ),
          _buildControlDivider(),

          // Button 3: PHIÊN ÂM
          Expanded(
            child: _buildControlButton(
              buttonKey: const Key('toggle-phonetic-button'),
              label: tr('PHIÊN ÂM'),
              activeColor: const Color(0xFFBAE6FD),
              isActive:
                  _hasExplicitLabelSelection && _showLabels && _showPhonetic,
              onTap: _togglePhonetic,
            ),
          ),
          _buildControlDivider(),

          // Button 4: DỊCH
          Expanded(
            child: _buildControlButton(
              buttonKey: const Key('toggle-meaning-button'),
              label: tr('DỊCH'),
              activeColor: const Color(0xFFFBCFE8),
              isActive:
                  _hasExplicitLabelSelection && _showLabels && _showMeaning,
              onTap: _toggleMeaning,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlDivider() {
    return Container(
      width: 2.0,
      color: AppColors.ink,
    );
  }

  Widget _buildControlButton({
    required Key buttonKey,
    required String label,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isActive ? activeColor : const Color(0xFFE2E8F0),
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 12.0,
                  fontWeight: FontWeight.w900,
                  color: isActive ? AppColors.ink : AppColors.mutedInk,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canUseCustomTemplate = ref.watch(entitlementProvider).can(
          AppCapability.aiScanAdvanced,
        );
    final offersSamples = _previewBytes == null &&
        ref.watch(firstStepsProvider).valueOrNull?.step == FirstStep.scan;
    final screenHeight = MediaQuery.of(context).size.height;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final maxSheetHeight = screenHeight * 0.88;

    return Material(
      color: Colors.transparent,
      child: SizedBox.expand(
        child: Stack(
          children: [
            // Transparent tap-outside area to close (barrier handled by route)
            Positioned.fill(
              child: GestureDetector(
                onTap: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
                behavior: HitTestBehavior.translucent,
              ),
            ),

            // Bottom Sheet Card pinned to bottom with natural content fit
            Align(
              alignment: Alignment.bottomCenter,
              child: GestureDetector(
                onTap: () {}, // Prevent tap through
                onVerticalDragEnd: (details) {
                  // Drag down to close
                  if (details.primaryVelocity != null &&
                      details.primaryVelocity! > 200 &&
                      Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    constraints: BoxConstraints(
                      maxWidth: 760,
                      maxHeight: maxSheetHeight,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(14),
                      ),
                      border: Border.all(
                        color: AppColors.ink,
                        width: 2.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ink,
                          blurRadius: 0,
                          offset: Offset(0, -3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: ScanPaperBackground(),
                          ),
                        ),
                        // Top-Left Neon Triangle (Restrained Memphis Accent)
                        const Positioned(
                          top: 0,
                          left: 0,
                          child: IgnorePointer(
                            child: NeoCornerTriangle(size: 44),
                          ),
                        ),
                        // Top-Left Dot Matrix (3x3)
                        const Positioned(
                          top: 36,
                          left: 32,
                          child: IgnorePointer(
                            child: NeoDotMatrix(
                              rows: 3,
                              columns: 3,
                              dotSize: 3.5,
                              spacing: 4.5,
                            ),
                          ),
                        ),

                        // Main Scrollable Content (Takes only the exact height needed)
                        ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(scrollbars: false),
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              20,
                              12,
                              20,
                              20 + bottomPadding,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Top Drag Handle Bar
                                Center(
                                  child: Container(
                                    width: 44,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: AppColors.ink,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Title & Close Button Header Row
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // As high as the close button.
                                    Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 52,
                                      ),
                                      alignment: Alignment.center,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            tr('Quét từ vựng qua ảnh'),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontFamily: 'Nunito',
                                              // On one line from a width of 360.
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.ink,
                                              letterSpacing: -0.2,
                                              height: 1.2,
                                            ),
                                          ),
                                          const ScanQuotaLabel(),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      child: NeoCloseButton(
                                        onTap: () {
                                          if (Navigator.of(context).canPop()) {
                                            Navigator.of(context).pop();
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Dynamic Image Preview & Labeled Result Widget
                                _buildImagePreviewWidget(),
                                _buildTopicChoice(),

                                // 2 Main Action Cards: "CHỤP ẢNH" & "TẢI ẢNH LÊN"
                                Padding(
                                  // Room for the shadow of the buttons.
                                  padding: const EdgeInsets.only(
                                      right: 4, bottom: 8),
                                  child: Row(
                                    children: [
                                      // Option 1: Chụp ảnh
                                      Expanded(
                                        child: _buildMainActionButton(
                                          buttonKey:
                                              const Key('pick-camera-button'),
                                          label: tr('CHỤP ẢNH'),
                                          backgroundColor: AppColors.yellow,
                                          iconWidget:
                                              const NeoCameraIcon(size: 38),
                                          onTap: _isProcessing
                                              ? null
                                              : _captureAndScan,
                                        ),
                                      ),
                                      const SizedBox(width: 16),

                                      // Option 2: Tải ảnh lên
                                      Expanded(
                                        child: _buildMainActionButton(
                                          buttonKey:
                                              const Key('pick-gallery-button'),
                                          label: tr('TẢI ẢNH LÊN'),
                                          backgroundColor: AppColors.mint,
                                          iconWidget:
                                              const NeoPhotoIcon(size: 36),
                                          onTap: _isProcessing
                                              ? null
                                              : () => _pickAndScan(
                                                  ScanImageSource.gallery),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (offersSamples)
                                  SamplePhotoChoice(
                                    onChosen:
                                        _isProcessing ? null : _scanSample,
                                  ),
                                NoteTemplateSelector(
                                  selectedTemplate: _selectedTemplate,
                                  customStyle: _customLabelStyle,
                                  canUseCustomTemplate: canUseCustomTemplate,
                                  onTemplateChanged: (template) {
                                    setState(
                                        () => _selectedTemplate = template);
                                  },
                                  onCustomStyleChanged: (style) {
                                    setState(() => _customLabelStyle = style);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Processing Overlay
            if (_isProcessing)
              Positioned.fill(
                child: ScanLoadingOverlay(status: _processingStatus),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainActionButton({
    required Key buttonKey,
    required String label,
    required Widget iconWidget,
    required Color backgroundColor,
    required VoidCallback? onTap,
  }) {
    return StickerButton(
      key: buttonKey,
      onPressed: onTap,
      semanticLabel: label,
      surfaceColor: backgroundColor,
      textColor: AppColors.ink,
      radius: 10,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
      expand: true,
      icon: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 42,
            child: Center(child: iconWidget),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
