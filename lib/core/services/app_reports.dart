import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../constants/app_version.dart';
import 'app_start_clock.dart';
import 'web_update/web_page.dart';
import 'supabase_service.dart';

typedef SendAppReport = Future<void> Function(
  String name,
  Map<String, Object?> params,
);

/// Tells the server that a signed-in person opened the app and which errors
/// the app met, for the admin pages. Nothing is sent before sign-in, and a
/// report that fails is dropped: it must never get in the way.
class AppReports {
  AppReports({required this.send, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final SendAppReport send;
  final DateTime Function() _now;

  /// Coming back after this long counts as opening the app again.
  static const reopenAfter = Duration(minutes: 30);
  static const _maxErrors = 20;

  String? _userId;
  DateTime? _lastSeen;
  int? _startMs;
  final _reported = <String>{};
  final _waiting = <Map<String, Object?>>[];
  AppLifecycleListener? _lifecycle;

  static String get _platform =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  /// Catches errors from the first line of the app. Call before `runApp`.
  static AppReports install() {
    millisecondsSinceStart();
    final reports = AppReports(
      send: (name, params) => SupabaseService.client
          .rpc(name, params: params)
          .timeout(const Duration(seconds: 15)),
    );
    // Errors while developing are read in the console.
    if (kDebugMode) return reports;
    final showFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      showFlutterError?.call(details);
      if (!details.silent) reports.error(details.exception, details.stack);
    };
    final showOtherError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      reports.error(error, stack);
      return showOtherError?.call(error, stack) ?? false;
    };
    return reports;
  }

  /// Follows sign-ins and returns to the app. Call once the server is ready.
  void follow(Stream<String?> userIds) {
    // A hidden tab draws nothing until someone looks: no start to measure.
    if (!isPageHidden()) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _startMs = millisecondsSinceStart(),
      );
    }
    userIds.listen(signedIn, onError: (_) {});
    _lifecycle = AppLifecycleListener(onHide: _seen, onResume: resumed);
  }

  void signedIn(String? userId) {
    if (userId == _userId) return;
    _userId = userId;
    if (userId == null) return;
    // After the first picture, so its time is known and nothing waits for us.
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
    WidgetsBinding.instance.ensureVisualUpdate();
    for (final report in _waiting) {
      unawaited(_send('report_app_error', report));
    }
    _waiting.clear();
  }

  void _seen() => _lastSeen = _now();

  void resumed() {
    final last = _lastSeen;
    if (_userId == null || last == null) return;
    if (_now().difference(last) >= reopenAfter) _open();
  }

  void _open() {
    if (_userId == null) return;
    _seen();
    unawaited(_send('log_app_open', {
      'p_platform': _platform,
      'p_app_version': appVersion,
      'p_start_ms': _startMs,
    }));
    // Only the first opening has a start to measure.
    _startMs = null;
  }

  void error(Object error, StackTrace? stack) {
    final message = '$error';
    if (_isNoConnection(message)) return;
    final where = '${stack ?? ''}'.trim();
    // Each error once per run; a loop must not flood the server.
    final key = '$message\n${where.split('\n').first}';
    if (_reported.length >= _maxErrors || !_reported.add(key)) return;
    final report = {
      'p_message': message.characters.take(1000).toString(),
      'p_stack': where.characters.take(4000).toString(),
      'p_platform': _platform,
      'p_app_version': appVersion,
    };
    if (_userId == null) {
      _waiting.add(report);
    } else {
      unawaited(_send('report_app_error', report));
    }
  }

  /// Being offline is not a fault of the app.
  static bool _isNoConnection(String message) => const [
        'SocketException',
        'ClientException',
        'TimeoutException',
        'AuthRetryableFetchException',
        'HandshakeException',
        'HTTP request failed',
        'NetworkImageLoadException',
      ].any(message.contains);

  Future<void> _send(String name, Map<String, Object?> params) async {
    try {
      await send(name, params);
    } catch (error) {
      debugPrint('App report was not sent: $error');
    }
  }

  @visibleForTesting
  void dispose() => _lifecycle?.dispose();
}
