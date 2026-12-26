import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/sticker_button.dart';
import 'camera_capture_session.dart';
import 'camera_capture_session_stub.dart'
    if (dart.library.js_interop) 'camera_capture_session_web.dart';

export 'camera_capture_session.dart';

class CameraCaptureView extends StatefulWidget {
  const CameraCaptureView({
    super.key,
    this.createSession = createWebCameraCaptureSession,
  });

  final CameraCaptureSessionFactory createSession;

  @override
  State<CameraCaptureView> createState() => _CameraCaptureViewState();
}

enum _CameraErrorKind { permissionDenied, noCamera, unavailable }

class _CameraCaptureViewState extends State<CameraCaptureView> {
  CameraCaptureSession? _session;
  List<WebCameraDevice> _cameras = const [];
  _CameraErrorKind? _errorKind;
  String? _errorMessage;
  bool _isInitializing = true;
  bool _isTakingPicture = false;
  int _initializationAttempt = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeCamera());
  }

  Future<void> _initializeCamera({
    WebCameraDevice? requestedCamera,
    CameraFacing facing = CameraFacing.back,
  }) async {
    final attempt = ++_initializationAttempt;
    await _disposeSession();
    if (!mounted || attempt != _initializationAttempt) return;

    setState(() {
      _isInitializing = true;
      _errorKind = null;
      _errorMessage = null;
    });

    try {
      // Web camera access requires a secure context. Browsers allow localhost
      // during development, but a deployed domain MUST use HTTPS or camera
      // permission/getUserMedia will fail.
      final session = widget.createSession();
      _session = session;
      await session.initialize(
        deviceId: requestedCamera?.deviceId,
        facing: facing,
      );

      if (!mounted || attempt != _initializationAttempt) {
        // Closing it earlier found no camera yet: the browser opened it since.
        if (identical(_session, session)) _session = null;
        await session.dispose();
        return;
      }

      if (requestedCamera == null) {
        for (var index = 0; index < session.devices.length; index++) {
          debugPrint(
              'Available camera [$index]: ${session.devices[index].label}');
        }
      }

      setState(() {
        _cameras = session.devices;
        _isInitializing = false;
      });
    } on CameraCaptureException catch (error) {
      _logCameraException('initialize', error);
      if (!mounted || attempt != _initializationAttempt) return;
      await _disposeSession();
      if (!mounted || attempt != _initializationAttempt) return;

      if (_isPermissionError(error.code)) {
        _showError(
          _CameraErrorKind.permissionDenied,
          tr('Cần cấp quyền camera để chụp ảnh.'),
        );
      } else if (_isNoCameraError(error.code)) {
        _showError(
          _CameraErrorKind.noCamera,
          tr('Không tìm thấy camera trên thiết bị này. Vui lòng đóng màn hình và dùng "Chọn từ thư viện" thay thế.'),
        );
      } else {
        _showError(
          _CameraErrorKind.unavailable,
          _cameraErrorMessage(tr('Không thể mở camera'), error),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Unexpected camera initialization error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted || attempt != _initializationAttempt) return;
      await _disposeSession();
      if (!mounted || attempt != _initializationAttempt) return;
      _showError(
        _CameraErrorKind.unavailable,
        tr('Không thể mở camera. Vui lòng thử lại.'),
      );
    }
  }

  /// A phone turns to its other side, whose main lens the browser picks. A
  /// computer does not say where its cameras look, so it takes the next one.
  void _switchCamera() {
    final session = _session;
    if (session == null || _isInitializing || _isTakingPicture) return;
    final facing = session.facing;
    if (facing != null) {
      unawaited(
        _initializeCamera(
          facing: facing == CameraFacing.back
              ? CameraFacing.front
              : CameraFacing.back,
        ),
      );
      return;
    }
    final selected = session.selectedDevice;
    final next = selected == null ? 0 : _cameras.indexOf(selected) + 1;
    unawaited(
      _initializeCamera(requestedCamera: _cameras[next % _cameras.length]),
    );
  }

  bool _isPermissionError(String code) {
    final normalized = code.toLowerCase();
    return normalized.contains('denied') ||
        normalized.contains('permission') ||
        normalized.contains('access') ||
        normalized.contains('notallowed');
  }

  bool _isNoCameraError(String code) {
    final normalized = code.toLowerCase();
    return normalized.contains('notfound') ||
        normalized.contains('devicesnotfound');
  }

  void _logCameraException(
    String operation,
    CameraCaptureException error,
  ) {
    debugPrint(
      'Camera $operation failed: '
      'code=${error.code}, description=${error.description ?? '(none)'}',
    );
  }

  String _cameraErrorMessage(
    String prefix,
    CameraCaptureException error,
  ) {
    final description = error.description?.trim();
    final detail = description == null || description.isEmpty
        ? error.code
        : '${error.code}: $description';
    return tr('{0} ({1}). Vui lòng thử lại.', [prefix, detail]);
  }

  void _showError(_CameraErrorKind kind, String message) {
    if (!mounted) return;
    setState(() {
      _errorKind = kind;
      _errorMessage = message;
      _isInitializing = false;
    });
  }

  Future<void> _takePicture() async {
    final session = _session;
    if (session == null || _isTakingPicture) return;

    setState(() {
      _isTakingPicture = true;
      _errorMessage = null;
    });

    try {
      final image = await session.takePicture();
      if (!mounted) return;
      Navigator.of(context).pop(image);
    } on CameraCaptureException catch (error) {
      _logCameraException('capture', error);
      if (!mounted) return;
      setState(() {
        _isTakingPicture = false;
        _errorMessage = _cameraErrorMessage(tr('Không thể chụp ảnh'), error);
      });
    } catch (error, stackTrace) {
      debugPrint('Unexpected camera capture error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _isTakingPicture = false;
        _errorMessage = tr('Không thể chụp ảnh. Vui lòng thử lại.');
      });
    }
  }

  Future<void> _disposeSession() async {
    final session = _session;
    _session = null;
    if (session != null) {
      await session.dispose();
    }
  }

  void _close() => Navigator.of(context).pop();

  @override
  void dispose() {
    _initializationAttempt++;
    final session = _session;
    _session = null;
    if (session != null) {
      unawaited(session.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final hasError =
        _errorKind != null || (session == null && !_isInitializing);
    final ready = !_isInitializing && !hasError;

    final picture = _PhotoFrame(
      aspectRatio: ready ? session!.aspectRatio : null,
      child: switch (ready) {
        true => session!.buildPreview(),
        false when hasError => _CameraErrorContent(
            kind: _errorKind ?? _CameraErrorKind.unavailable,
            message: _errorMessage ?? tr('Không thể mở camera.'),
            onRetry: () => unawaited(_initializeCamera()),
            onClose: _close,
          ),
        false => const Center(
            child: CircularProgressIndicator(
              key: Key('web-camera-loading'),
              color: AppColors.ink,
            ),
          ),
      },
    );
    final shutter = _ShutterButton(
      onPressed: ready && !_isTakingPicture ? _takePicture : null,
      isBusy: _isTakingPicture,
    );
    final switchButton = _RoundButton(
      key: const Key('camera-switch-button'),
      icon: Icons.cameraswitch_rounded,
      label: tr('Đổi camera'),
      color: AppColors.mint,
      onPressed: ready && !_isTakingPicture ? _switchCamera : null,
    );
    // Same size as the switch button, so the shutter stays in the middle.
    final switchSlot = SizedBox.square(
      dimension: _RoundButton.size,
      child: _cameras.length > 1 ? switchButton : null,
    );
    const emptySlot = SizedBox.square(dimension: _RoundButton.size);

    return Scaffold(
      body: GraphPaperBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // A phone on its side has no room for buttons under the picture.
              final sideways = constraints.maxHeight < 480 &&
                  constraints.maxWidth > constraints.maxHeight;
              final message = ready ? _errorMessage : null;
              // One tree for both ways of holding the phone: moving the live
              // video to another parent makes the browser pause it.
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Flex(
                    direction: sideways ? Axis.horizontal : Axis.vertical,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _header(),
                            Expanded(child: picture),
                            if (message != null)
                              _Note(text: message, color: AppColors.coral)
                            else if (ready && !sideways)
                              _Note(
                                text: tr('Đưa đồ vật vào giữa khung nhé!'),
                                color: AppColors.paleGold,
                              ),
                          ],
                        ),
                      ),
                      if (!hasError)
                        Padding(
                          padding: sideways
                              ? const EdgeInsets.only(right: 16)
                              : const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          child: Flex(
                            direction:
                                sideways ? Axis.vertical : Axis.horizontal,
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [emptySlot, shutter, switchSlot],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(
          children: [
            _RoundButton(
              key: const Key('web-camera-close-button'),
              icon: Icons.close_rounded,
              label: tr('Hủy/Đóng'),
              color: AppColors.softWhite,
              onPressed: _close,
            ),
            Expanded(
              child: Text(
                tr('Chụp ảnh'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox.square(dimension: _RoundButton.size),
          ],
        ),
      );
}

/// White photo-print frame around the live picture.
class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.aspectRatio, required this.child});

  /// Null fills the free space: nothing is shown yet, or an error is.
  final ValueListenable<double>? aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ratio = aspectRatio;
    final inside = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ratio == null
          ? ColoredBox(
              color: AppColors.cream,
              child: SizedBox.expand(child: child),
            )
          : ValueListenableBuilder(
              valueListenable: ratio,
              child: child,
              builder: (_, value, child) =>
                  AspectRatio(aspectRatio: value, child: child),
            ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 20, 12),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.softWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.ink, width: 2.8),
            boxShadow: const [
              BoxShadow(color: AppColors.ink, offset: Offset(4, 5)),
            ],
          ),
          child: Padding(padding: const EdgeInsets.all(12), child: inside),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.ink, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  static const double size = 52;

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => _InkCircle(
        size: size,
        color: color,
        label: label,
        onPressed: onPressed,
        child: Icon(icon, size: 26, color: AppColors.ink),
      );
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed, required this.isBusy});

  final VoidCallback? onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => _InkCircle(
        key: const Key('web-camera-capture-button'),
        size: 88,
        color: AppColors.softWhite,
        label: tr('Chụp'),
        onPressed: onPressed,
        child: Container(
          width: 66,
          height: 66,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.yellow,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2.4),
          ),
          child: isBusy
              ? const SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.ink,
                  ),
                )
              : const Icon(
                  Icons.camera_alt_rounded,
                  size: 32,
                  color: AppColors.ink,
                ),
        ),
      );
}

/// Round sticker button: ink outline and a hard shadow it sinks into.
class _InkCircle extends StatefulWidget {
  const _InkCircle({
    super.key,
    required this.size,
    required this.color,
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final double size;
  final Color color;
  final String label;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<_InkCircle> createState() => _InkCircleState();
}

class _InkCircleState extends State<_InkCircle> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return Tooltip(
      message: widget.label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.label,
        child: Opacity(
          opacity: enabled ? 1 : .5,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 80),
            width: widget.size,
            height: widget.size,
            transform: Matrix4.translationValues(0, _pressed ? 4 : 0, 0),
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(0, _pressed ? 0 : 4),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2.8),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onPressed,
                onHighlightChanged: _setPressed,
                child: Center(child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraErrorContent extends StatelessWidget {
  const _CameraErrorContent({
    required this.kind,
    required this.message,
    required this.onRetry,
    required this.onClose,
  });

  final _CameraErrorKind kind;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final canRetry = kind != _CameraErrorKind.noCamera;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.pink,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 2.8),
                ),
                child: Icon(
                  kind == _CameraErrorKind.permissionDenied
                      ? Icons.no_photography_rounded
                      : Icons.videocam_off_rounded,
                  size: 46,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                message,
                key: const Key('web-camera-error-message'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              if (canRetry) ...[
                StickerButton(
                  key: const Key('web-camera-retry-button'),
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: tr('Thử lại'),
                  surfaceColor: AppColors.yellow,
                  textColor: AppColors.ink,
                  fontSize: 15,
                  minHeight: 48,
                  expand: true,
                ),
                const SizedBox(height: 14),
              ],
              StickerButton(
                key: const Key('web-camera-error-close-button'),
                onPressed: onClose,
                label: kind == _CameraErrorKind.noCamera
                    ? tr('Đóng để chọn từ thư viện')
                    : tr('Hủy/Đóng'),
                textColor: AppColors.ink,
                fontSize: 15,
                minHeight: 48,
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
