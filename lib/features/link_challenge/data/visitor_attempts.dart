import 'package:shared_preferences/shared_preferences.dart';

/// Remembers on this device what someone played before having an account.
class VisitorAttempts {
  const VisitorAttempts();

  static const _prefix = 'link_challenge.attempt.';
  static const _pending = 'link_challenge.pending';

  Future<String?> of(String code) async =>
      (await SharedPreferences.getInstance()).getString('$_prefix$code');

  /// The newest game is the one that moves to a new account.
  Future<void> save(String code, String attemptId) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('$_prefix$code', attemptId);
    await preferences.setString(_pending, attemptId);
  }

  Future<String?> pending() async =>
      (await SharedPreferences.getInstance()).getString(_pending);

  Future<void> clearPending() async =>
      (await SharedPreferences.getInstance()).remove(_pending);
}
