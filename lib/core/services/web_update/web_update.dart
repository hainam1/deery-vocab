import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../../features/settings/presentation/providers/cloud_backup_consent_provider.dart'
    show photoSyncPendingProvider;
import 'web_page.dart' as page;

/// Loads the newer version when set: there is one, and the person may ask for
/// it. Null while this is the newest version, or after "not now".
final webUpdateProvider = StateProvider<VoidCallback?>((_) => null);

/// Pages that look the same after loading again.
const webUpdateRoutes = ['/home', '/storage', '/pet-shop', '/friends'];

/// Keeps the tab from loading again while [when]: something on the page would
/// be lost. Dialogs and pages on top of others already do.
class HoldWebUpdate extends StatefulWidget {
  const HoldWebUpdate({super.key, this.when = true, required this.child});

  final bool when;
  final Widget child;

  static int _holds = 0;
  static bool get active => _holds > 0;

  @override
  State<HoldWebUpdate> createState() => _HoldWebUpdateState();
}

class _HoldWebUpdateState extends State<HoldWebUpdate> {
  @override
  void initState() {
    super.initState();
    if (widget.when) HoldWebUpdate._holds++;
  }

  @override
  void didUpdateWidget(HoldWebUpdate old) {
    super.didUpdateWidget(old);
    if (widget.when != old.when) HoldWebUpdate._holds += widget.when ? 1 : -1;
  }

  @override
  void dispose() {
    if (widget.when) HoldWebUpdate._holds--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The browser tab, replaced in tests.
class WebTab {
  const WebTab();

  bool get isHidden => page.isPageHidden();
  Stream<bool> get hiddenChanges => page.pageHiddenChanges();
  bool reloadOnceFor(String build) => page.reloadPageOnceFor(build);
  void reload() => page.reloadPage();

  /// The build on the server; null when it cannot be told now.
  Future<String?> publishedBuild() async {
    try {
      final answer = await http
          .get(Uri.base.resolve(
              '/version.json?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 15));
      if (answer.statusCode != 200) return null;
      final version = jsonDecode(answer.body);
      final build = version is Map ? version['build_number'] : null;
      return build is String && build.isNotEmpty ? build : null;
    } catch (_) {
      return null;
    }
  }
}

/// Brings an open tab to the version on the server, at a moment when nobody is
/// disturbed: while the tab is hidden, or on the way to another main page.
///
/// Does nothing in the installed apps, nor in a web build without a number.
class WebUpdateRuntime extends ConsumerStatefulWidget {
  const WebUpdateRuntime({
    super.key,
    required this.router,
    required this.child,
    this.tab = const WebTab(),
    this.build = const String.fromEnvironment('WEB_BUILD'),
    this.now = DateTime.now,
  });

  final GoRouter router;
  final Widget child;
  final WebTab tab;

  /// The number of the running version.
  final String build;
  final DateTime Function() now;

  static const checkEvery = Duration(minutes: 5);

  /// The servers around the world do not change at the same moment.
  static const settleTime = Duration(minutes: 1);

  /// Shorter absences are a look at another tab, or the choice of a photo.
  static const awayAfter = Duration(seconds: 30);

  /// Until the address of the new page is in the browser.
  static const _afterMove = Duration(milliseconds: 500);

  @override
  ConsumerState<WebUpdateRuntime> createState() => _WebUpdateRuntimeState();
}

class _WebUpdateRuntimeState extends ConsumerState<WebUpdateRuntime> {
  Timer? _everyFewMinutes;
  Timer? _settle;
  Timer? _away;
  Timer? _move;
  StreamSubscription<bool>? _hiddenChanges;
  ProviderSubscription<AsyncValue<int?>>? _unsentPhotos;
  DateTime? _hiddenSince;
  bool _checking = false;
  late String _path = _currentPath;

  /// The newer version, and whether all servers have it by now.
  String? _found;
  bool _ready = false;

  bool get _enabled => widget.build.isNotEmpty;

  String get _currentPath =>
      widget.router.routerDelegate.currentConfiguration.uri.path;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    widget.router.routerDelegate.addListener(_moved);
    _hiddenChanges = widget.tab.hiddenChanges.listen(_hiddenChanged);
    if (widget.tab.isHidden) _hiddenChanged(true);
    _everyFewMinutes =
        Timer.periodic(WebUpdateRuntime.checkEvery, (_) => _check());
  }

  @override
  void dispose() {
    if (_enabled) widget.router.routerDelegate.removeListener(_moved);
    _hiddenChanges?.cancel();
    _unsentPhotos?.close();
    for (final timer in [_everyFewMinutes, _settle, _away, _move]) {
      timer?.cancel();
    }
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    final published = await widget.tab.publishedBuild();
    _checking = false;
    if (!mounted || published == null) return;
    if (published == widget.build) {
      // Also after a release was taken back.
      _settle?.cancel();
      if (_found != null) _setReady(null);
      return;
    }
    if (published == _found) return;
    _setReady(null);
    _found = published;
    _settle?.cancel();
    _settle = Timer(WebUpdateRuntime.settleTime, () => _setReady(published));
  }

  void _setReady(String? build) {
    _found = build;
    _ready = build != null;
    _unsentPhotos?.close();
    _unsentPhotos = !_ready
        ? null
        : ref.listenManual(photoSyncPendingProvider, (_, __) {
            if (_isAway) _update();
          });
    ref.read(webUpdateProvider.notifier).state =
        _ready ? widget.tab.reload : null;
    if (_isAway) _update();
  }

  bool get _isAway {
    final since = _hiddenSince;
    return since != null &&
        widget.now().difference(since) >= WebUpdateRuntime.awayAfter;
  }

  void _hiddenChanged(bool hidden) {
    _away?.cancel();
    if (hidden) {
      _hiddenSince = widget.now();
      _away = Timer(WebUpdateRuntime.awayAfter, _update);
      return;
    }
    // Phones stop the timer of a hidden tab, so look again on the way back.
    final wasAway = _isAway;
    _hiddenSince = null;
    if (wasAway) _update();
    _check();
  }

  void _moved() {
    final path = _currentPath;
    if (path == _path) return;
    _path = path;
    _move?.cancel();
    if (_ready) _move = Timer(WebUpdateRuntime._afterMove, _update);
  }

  void _update() {
    final build = _found;
    if (mounted && _ready && build != null && _nothingToLose) {
      widget.tab.reloadOnceFor(build);
    }
  }

  bool get _nothingToLose =>
      webUpdateRoutes.contains(_currentPath) &&
      !widget.router.canPop() &&
      !HoldWebUpdate.active &&
      !_isTyping &&
      _allPhotosSent;

  bool get _allPhotosSent {
    final count = _unsentPhotos?.read();
    return count != null && !count.isLoading && (count.valueOrNull ?? 0) == 0;
  }

  static bool get _isTyping {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
