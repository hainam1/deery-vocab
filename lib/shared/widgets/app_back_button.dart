import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/tr.dart';
import '../navigation/popup_box.dart';

/// The one way back at the top left of a page: a plain arrow, or a cross in a
/// popup box.
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.fallback = '/home',
    this.tooltip,
    this.onPressed,
  });

  /// Opened when there is no page to go back to.
  final String fallback;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip ?? tr('Quay lại'),
        icon: Icon(PopupBoxScope.backIcon(context), size: 28),
        onPressed: onPressed ??
            () => context.canPop() ? context.pop() : context.go(fallback),
      );
}
