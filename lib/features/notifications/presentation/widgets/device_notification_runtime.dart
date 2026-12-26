import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/device_notification_provider.dart';

/// Asks once for permission to post notifications, keeps the study reminders
/// planned, and opens the right page when one is tapped.
///
/// Friend requests and challenges are not shown here: the connection to the
/// server closes when the app goes to the background, so they need a push
/// service.
class DeviceNotificationRuntime extends ConsumerStatefulWidget {
  const DeviceNotificationRuntime({
    required this.router,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<DeviceNotificationRuntime> createState() =>
      _DeviceNotificationRuntimeState();
}

class _DeviceNotificationRuntimeState
    extends ConsumerState<DeviceNotificationRuntime>
    with WidgetsBindingObserver {
  StreamSubscription<String>? _opened;
  String? _pendingRoute;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    final device = ref.read(deviceNotificationsProvider);
    if (!device.isSupported) return;
    WidgetsBinding.instance.addObserver(this);
    widget.router.routerDelegate.addListener(_onPageChanged);
    _opened = device.openedRoutes.listen((route) {
      _pendingRoute = route;
      _onPageChanged();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.router.routerDelegate.removeListener(_onPageChanged);
    unawaited(_opened?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(ref
        .read(deviceNotificationSettingsProvider.notifier)
        .refresh()
        .catchError((Object error) =>
            debugPrint('Reminder refresh failed (${error.runtimeType}).')));
  }

  /// Home is where setup and sign-in end, so both wait for it.
  void _onPageChanged() {
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    final signedIn = ref.read(deviceNotificationUserIdProvider) != null;
    if (!signedIn || path == '/auth' || path == '/onboarding') return;
    final route = _pendingRoute;
    if (route != null) {
      _pendingRoute = null;
      // After this frame: the router is still finishing its own change.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && route != path) widget.router.go(route);
      });
      WidgetsBinding.instance.scheduleFrame();
    }
    if (path == '/home') unawaited(_askOnce());
  }

  Future<void> _askOnce() async {
    if (_asking) return;
    _asking = true;
    try {
      final settings =
          await ref.read(deviceNotificationSettingsProvider.future);
      if (!mounted || settings == null || settings.enabled != null) return;
      await ref
          .read(deviceNotificationSettingsProvider.notifier)
          .setEnabled(true);
    } on Object catch (error) {
      debugPrint('Notification permission failed (${error.runtimeType}).');
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(deviceNotificationsProvider).isSupported) {
      return widget.child;
    }
    ref.listen(
      deviceNotificationUserIdProvider,
      (previous, next) {
        if (previous != null && next != previous) {
          unawaited(ref.read(deviceNotificationsProvider).cancelAll());
        }
      },
    );
    return widget.child;
  }
}
