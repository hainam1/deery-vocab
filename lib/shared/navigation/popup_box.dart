import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/responsive_layout.dart';
import 'bottom_nav_bar.dart';

/// Pages that open in a small box over the current page when there is room.
const popupBoxRoutes = [
  '/quests',
  '/solo-arena',
  '/challenge',
  '/avatar',
  '/class',
  '/duo',
  '/hunt',
  '/recap',
  '/word-card',
  '/object-box',
  '/notifications',
  '/settings',
  '/groups',
  '/guide',
];

/// Whether [route] is drawn over another page instead of replacing it.
bool isOverlayRoute(String route) =>
    route == '/scan' || popupBoxRoutes.contains(route);

/// Phones, also in landscape, keep these pages full screen.
bool popupBoxFits(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= ResponsiveBreakpoints.mobileMax && size.height >= 480;
}

/// Marks a page that is shown inside a [PopupBox].
class PopupBoxScope extends InheritedWidget {
  const PopupBoxScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PopupBoxScope>() != null;

  /// A box is closed; a full page goes back.
  static IconData backIcon(BuildContext context) =>
      of(context) ? Icons.close_rounded : Icons.arrow_back_rounded;

  @override
  bool updateShouldNotify(PopupBoxScope oldWidget) => false;
}

/// Opens [route] from a page that may be in a box. The box makes way for the
/// new page, so it is not waiting underneath.
Future<void> openFromPopupBox(BuildContext context, String route) async {
  if (!PopupBoxScope.of(context)) {
    await context.push(route);
  } else if (isOverlayRoute(route)) {
    context.pushReplacement(route);
  } else {
    context.go(route);
  }
}

/// The floating frame around a page from [popupBoxRoutes].
class PopupBox extends StatelessWidget {
  const PopupBox({super.key, required this.backdrop, required this.child});

  static const maxWidth = 560.0;
  static const maxHeight = 720.0;
  static const _radius = 24.0;

  /// Shown behind the box when it is the first page, such as after opening
  /// its web address directly.
  final Widget backdrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    void close() => context.canPop() ? context.pop() : context.go('/home');

    final media = MediaQuery.of(context);
    final box = Padding(
      padding: media.viewInsets + media.padding + const EdgeInsets.all(24),
      child: Center(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(
              min(maxWidth, constraints.maxWidth),
              min(maxHeight, constraints.maxHeight),
            );
            return Container(
              key: const Key('popup-box'),
              width: size.width,
              height: size.height,
              decoration: BoxDecoration(
                color: AppColors.softWhite,
                borderRadius: BorderRadius.circular(_radius),
                boxShadow: const [
                  BoxShadow(color: AppColors.ink, offset: Offset(5, 5)),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(color: AppColors.ink, width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_radius),
                child: MediaQuery(
                  data: media.copyWith(
                    size: size,
                    padding: EdgeInsets.zero,
                    viewPadding: EdgeInsets.zero,
                    viewInsets: EdgeInsets.zero,
                  ),
                  child: SideNavScope(
                    active: false,
                    child: PopupBoxScope(child: child),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    return Actions(
      actions: {
        // Esc on a keyboard.
        DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => close()),
      },
      child: Focus(
        autofocus: true,
        child: ModalRoute.of(context)?.isFirst ?? false
            ? Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeFocus(
                      child: ExcludeSemantics(
                        child: IgnorePointer(child: backdrop),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      key: const Key('popup-box-outside'),
                      behavior: HitTestBehavior.opaque,
                      onTap: close,
                      child: const ColoredBox(color: Color(0x66000000)),
                    ),
                  ),
                  Positioned.fill(child: box),
                ],
              )
            : box,
      ),
    );
  }
}
