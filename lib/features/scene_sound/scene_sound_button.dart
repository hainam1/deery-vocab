import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/tr.dart';
import '../../shared/navigation/popup_box.dart';
import '../../shared/widgets/scene_button.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import 'scene_sound_controller.dart';
import 'scene_sounds.dart';

/// The loudspeaker on a picture of the scenery [sceneryId].
///
/// It also tells the controller that the picture can be seen, so its sound
/// stops when the page is covered or left. Only this button is rebuilt when the
/// sound changes, never the picture.
class SceneSoundButton extends ConsumerStatefulWidget {
  const SceneSoundButton({
    super.key,
    required this.kind,
    required this.sceneryId,
    this.anyChoice = false,
  });

  /// `background` or `map`.
  final SceneSoundChoice kind;
  final String? sceneryId;

  /// On for either choice, as on the shop stage, which shows both in turn.
  final bool anyChoice;

  @override
  ConsumerState<SceneSoundButton> createState() => _SceneSoundButtonState();
}

class _SceneSoundButtonState extends ConsumerState<SceneSoundButton> {
  late final SceneSoundController _sounds;

  @override
  void initState() {
    super.initState();
    _sounds = ref.read(sceneSoundProvider.notifier);
  }

  @override
  void dispose() {
    _sounds.show(this, null);
    super.dispose();
  }

  /// Whether this page is in front. A page on top of the whole app stops the
  /// tickers below it; one beside this page takes its place as the current one.
  bool get _inView {
    final route = ModalRoute.of(context);
    return TickerMode.valuesOf(context).enabled &&
        (route?.isCurrent ?? true) &&
        // The Home page drawn behind a box that was opened by its address.
        !isOverlayRoute(route?.settings.name ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(sceneSoundProvider.select((choice) => widget.anyChoice
        ? choice != SceneSoundChoice.off
        : choice == widget.kind));
    // Before the shop answers, the pictures only show a stand-in. Nobody has
    // to ask while the sound is off.
    final known = !on ||
        (ref.watch(shopOwnerProvider) != null &&
            ref.watch(
                shopProvider.select((shop) => shop.hasValue || shop.hasError)));
    _sounds.show(
      this,
      known && _inView
          ? (
              kind: widget.kind,
              sceneryId: widget.sceneryId,
              anyChoice: widget.anyChoice,
            )
          : null,
    );
    return SceneButton(
      label: on ? tr('Tắt âm thanh') : tr('Bật âm thanh'),
      icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
      onPressed: () => _sounds.choose(on ? SceneSoundChoice.off : widget.kind),
    );
  }
}
