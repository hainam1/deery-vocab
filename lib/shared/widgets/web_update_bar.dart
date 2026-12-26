import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/web_update/web_update.dart';
import '../navigation/bottom_nav_bar.dart';
import 'sticker_button.dart';

/// Offers the newer version of the web app to someone who stays on one page.
/// The tab otherwise changes by itself, see [WebUpdateRuntime].
class WebUpdateBar extends ConsumerWidget {
  const WebUpdateBar({super.key, required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(webUpdateProvider);
    final aboveMenu =
        SideNavScope.of(context) ? 0.0 : BottomNavBar.contentHeight;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (show && update != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + aboveMenu + 12,
            child: Center(
              heightFactor: 1,
              child: Semantics(
                liveRegion: true,
                container: true,
                explicitChildNodes: true,
                child: Material(
                  key: const Key('web-update-bar'),
                  color: AppColors.softWhite,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.ink, width: 2.2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 4, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            tr('Có bản mới'),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontFamily: 'Nunito',
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        StickerButton(
                          key: const Key('web-update-now'),
                          label: tr('Cập nhật'),
                          surfaceColor: AppColors.yellow,
                          minHeight: 44,
                          fontSize: 14,
                          onPressed: update,
                        ),
                        const SizedBox(width: 4),
                        Semantics(
                          label: tr('Để sau'),
                          child: IconButton(
                            key: const Key('web-update-later'),
                            color: AppColors.ink,
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => ref
                                .read(webUpdateProvider.notifier)
                                .state = null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
