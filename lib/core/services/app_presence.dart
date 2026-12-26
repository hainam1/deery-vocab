import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../constants/app_version.dart';
import '../utils/random_uuid.dart';
import 'app_presence_send.dart';
import 'supabase_service.dart';
import 'web_update/web_page.dart';

typedef SendPresence = Future<void> Function(
  Map<String, Object?> params,
  String accessToken,
);

/// Tells the server that a signed-in person has the app on the screen, and
/// when that ends, for the admin pages. A message that fails is dropped: the
/// next one says the same, and silence means that the person is gone.
class AppPresence {
  AppPresence({
    required this.accessToken,
    this.send = sendPresence,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The server counts a person as gone after 75 seconds without a message, so
  /// one may get lost.
  static const interval = Duration(seconds: 30);

  /// After this long without a touch the person is not using the app, though
  /// it is open. The server has the same limit.
  static const idleAfter = Duration(minutes: 5);

  final String? Function() accessToken;
  final SendPresence send;
  final DateTime Function() _now;
  final _visitId = createRandomUuidV4();

  String? _userId;

  /// Kept for the last message, which is sent when the session is gone.
  String? _token;
  bool _isShown = true;
  bool _isHere = false;
  int _messages = 0;
  late DateTime _touchedAt = _now();
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  StreamSubscription<String?>? _users;

  /// Follows sign-ins, touches, and the app leaving the screen.
  void follow(Stream<String?> userIds) {
    if (isPageHidden()) {
      // A tab that loaded itself again while nobody looks at it.
      _isShown = false;
      pageHiddenChanges()
          .firstWhere((hidden) => !hidden)
          .then((_) => shown(), onError: (_) {});
    }
    _users = userIds.listen(signedIn, onError: (_) {});
    _lifecycle = AppLifecycleListener(
      onShow: shown,
      onResume: shown,
      onHide: hidden,
      onDetach: hidden,
    );
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    HardwareKeyboard.instance.addHandler(_key);
  }

  void signedIn(String? userId) {
    if (userId == _userId) {
      // A renewed session: the server refused what we said with the old one.
      if (_isHere && accessToken() != _token) _say(here: true);
      return;
    }
    _leave();
    _userId = userId;
    _token = null;
    _touchedAt = _now();
    _arrive();
  }

  void shown() {
    _isShown = true;
    if (!_isHere) _touchedAt = _now();
    _arrive();
  }

  void hidden() {
    _isShown = false;
    _leave();
  }

  /// Any sign of the person: a touch, the mouse, a key.
  void touched() {
    final wasIdle = _now().difference(_touchedAt) >= idleAfter;
    _touchedAt = _now();
    if (!_isShown) {
      shown();
    } else if (_isHere && wasIdle) {
      _say(here: true);
    }
  }

  void _pointer(PointerEvent event) => touched();

  bool _key(KeyEvent event) {
    touched();
    return false;
  }

  void _arrive() {
    if (_isHere || !_isShown || _userId == null) return;
    _isHere = true;
    _say(here: true);
    _timer = Timer.periodic(interval, (_) => _say(here: true));
  }

  void _leave() {
    if (!_isHere) return;
    _isHere = false;
    _timer?.cancel();
    _timer = null;
    _say(here: false);
  }

  void _say({required bool here}) {
    // Signing out empties the session before we hear of it.
    if (here) _token = accessToken() ?? _token;
    final token = _token;
    if (token == null) return;
    unawaited(_try(
      {
        'p_visit_id': _visitId,
        'p_message_no': ++_messages,
        'p_here': here,
        'p_idle_seconds': _now().difference(_touchedAt).inSeconds,
        'p_platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
        'p_app_version': appVersion,
      },
      token,
    ));
  }

  Future<void> _try(Map<String, Object?> params, String token) async {
    try {
      await send(params, token);
    } catch (error) {
      debugPrint('Presence was not sent: $error');
    }
  }

  /// The access token of the current session.
  static String? currentToken() =>
      SupabaseService.auth.currentSession?.accessToken;

  @visibleForTesting
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    unawaited(_users?.cancel());
    if (_lifecycle == null) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    HardwareKeyboard.instance.removeHandler(_key);
  }
}
