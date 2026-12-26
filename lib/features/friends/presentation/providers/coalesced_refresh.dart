/// Runs one refresh at a time. A call that arrives while one is running asks for
/// one more pass, because the running pass may have read the server before the
/// change that caused the call.
final class CoalescedRefresh {
  CoalescedRefresh(this._pass);

  final Future<void> Function() _pass;
  Future<void>? _active;
  bool _again = false;

  Future<void> call() {
    final active = _active;
    if (active != null) {
      _again = true;
      return active;
    }
    return _active = _run().whenComplete(() => _active = null);
  }

  Future<void> _run() async {
    do {
      _again = false;
      await _pass();
    } while (_again);
  }
}
