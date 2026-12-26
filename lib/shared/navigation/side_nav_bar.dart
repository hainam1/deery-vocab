part of 'bottom_nav_bar.dart';

/// Marks a page that is already next to the [SideNavBar].
class SideNavScope extends InheritedWidget {
  const SideNavScope({super.key, this.active = true, required super.child});

  /// False inside a box, which does not fill the page.
  final bool active;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SideNavScope>()?.active ??
      false;

  @override
  bool updateShouldNotify(SideNavScope oldWidget) => active != oldWidget.active;
}

/// Puts the menu on the left of [child] in desktop-sized windows.
///
/// It lives in the router shell, so the menu stays still while pages change.
class AdaptiveNavShell extends StatelessWidget {
  const AdaptiveNavShell({
    super.key,
    required this.location,
    this.openBox,
    this.unread = 0,
    required this.child,
  });

  static const compactWidth = 100.0;
  static const fullWidth = 236.0;
  static const _withoutMenu = ['/auth', '/reset-password', '/onboarding'];

  /// The page that fills the window, below any box.
  final String location;

  /// The route of the box on top, if one is open.
  final String? openBox;
  final int unread;
  final Widget child;

  static bool hasMenu(BuildContext context, String location) =>
      MediaQuery.sizeOf(context).width >= ResponsiveBreakpoints.tabletMax &&
      !_withoutMenu.any(location.startsWith);

  @override
  Widget build(BuildContext context) {
    final menu = hasMenu(context, location);
    final media = MediaQuery.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (menu)
          SideNavBar(
            location: location,
            openBox: openBox,
            unread: unread,
            compact: MediaQuery.sizeOf(context).width < 1280,
          ),
        // The page keeps its place in the tree with and without the menu.
        Expanded(
          key: const ValueKey('nav-shell-page'),
          child: MediaQuery(
            // Text is read from further away on a desktop screen.
            data: menu
                ? media.copyWith(
                    textScaler:
                        TextScaler.linear(media.textScaler.scale(1) * 1.12),
                  )
                : media,
            child: SideNavScope(active: menu, child: child),
          ),
        ),
      ],
    );
  }
}

/// Menu for desktop-sized windows, with a name next to every icon.
class SideNavBar extends StatelessWidget {
  const SideNavBar({
    super.key,
    required this.location,
    this.openBox,
    this.unread = 0,
    this.compact = false,
  });

  final String location;
  final String? openBox;
  final int unread;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget item(
      String route,
      String label, {
      required CustomPainter painter,
      List<String> also = const [],
    }) {
      final active = [route, ...also]
          .any((path) => location == path || location.startsWith('$path/'));
      return _SideNavItem(
        key: Key('side-nav-${route.substring(1)}'),
        icon: _FramedNavIcon(isActive: active, painter: painter),
        label: label,
        active: active,
        compact: compact,
        onTap: () => context.go(route),
      );
    }

    void toggleBox(String route) {
      if (openBox == route) {
        context.canPop() ? context.pop() : context.go('/home');
      } else if (openBox != null) {
        context.pushReplacement(route);
      } else {
        context.push(route);
      }
    }

    Widget boxItem(String route, String label, IconData icon, {int badge = 0}) {
      final active = openBox == route;
      return _SideNavItem(
        key: Key('side-nav-${route.substring(1)}'),
        icon: Badge(
          isLabelVisible: badge > 0,
          label: Text(badge > 99 ? '99+' : '$badge'),
          backgroundColor: AppColors.coral,
          textColor: _ink,
          child: _FramedNavIcon(isActive: active, icon: icon),
        ),
        label: label,
        semanticLabel: badge == 0
            ? label
            : tr('Thông báo, {0} thông báo chưa đọc', [badge]),
        active: active,
        compact: compact,
        onTap: () => toggleBox(route),
      );
    }

    return Material(
      color: _cream,
      child: Container(
        key: const Key('side-nav-bar'),
        width: compact
            ? AdaptiveNavShell.compactWidth
            : AdaptiveNavShell.fullWidth,
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: _ink, width: 2.8)),
        ),
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(compact ? 8 : 16, 20, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!compact) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Deery Vocab',
                            style: TextStyle(
                              color: _ink,
                              fontFamily: 'Nunito',
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Padding(
                      padding:
                          EdgeInsets.only(right: compact ? 6 : 12, bottom: 20),
                      child: StickerButton(
                        key: const Key('side-nav-scan'),
                        onPressed: () => context.push('/scan'),
                        semanticLabel: tr('Quét ảnh từ vựng'),
                        label: compact ? null : tr('Quét ảnh từ vựng'),
                        icon: const Icon(Icons.photo_camera_rounded, size: 26),
                        surfaceColor: _cameraOrange,
                        edgeColor: const Color(0xFFC96F00),
                        textColor: _ink,
                        borderColor: _ink,
                        fontSize: 15,
                        minHeight: 58,
                        radius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        expand: true,
                      ),
                    ),
                    item('/home', tr('Trang chủ'),
                        painter: const _HouseIconPainter()),
                    item('/storage', tr('Thư viện'),
                        painter: const _BookIconPainter(),
                        also: const ['/scan-overlay']),
                    item('/pet-shop', tr('Cửa hàng'),
                        painter: const _ShopIconPainter()),
                    item('/friends', tr('Bạn bè'),
                        painter: const _FriendsIconPainter()),
                    boxItem('/groups', tr('Lớp học'), Icons.school_rounded),
                    boxItem('/quests', tr('Nhiệm vụ'), Icons.flag_rounded),
                    boxItem('/solo-arena', tr('Đấu trường'),
                        Icons.sports_esports_rounded),
                    boxItem('/notifications', tr('Thông báo'),
                        Icons.notifications_rounded,
                        badge: unread),
                  ],
                ),
              )),
              // Always at the bottom, also when the rest scrolls.
              Padding(
                padding: EdgeInsets.fromLTRB(compact ? 8 : 16, 4, 8, 14),
                child:
                    boxItem('/settings', tr('Cài đặt'), Icons.settings_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    super.key,
    required this.icon,
    required this.label,
    this.semanticLabel,
    required this.active,
    required this.compact,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final String? semanticLabel;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: _ink,
        fontFamily: 'Nunito',
        fontSize: compact ? 12 : 16,
        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          hoverColor: _blue.withValues(alpha: .1),
          child: Ink(
            decoration: BoxDecoration(
              color: active ? _blue.withValues(alpha: .18) : null,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(6),
            child: compact
                ? Column(
                    children: [icon, const SizedBox(height: 4), text],
                  )
                : Row(
                    children: [
                      icon,
                      const SizedBox(width: 14),
                      Expanded(child: text),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
