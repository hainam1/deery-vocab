import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../pet_shop/presentation/widgets/shop_item_tile.dart' show rarityColor;
import 'duo_pet_art.dart';
import 'duo_pet_models.dart';

/// The moment the egg opens: it shakes, flashes, and shows who was inside.
Future<void> showDuoHatch(BuildContext context, DuoPet duo) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DuoHatch(duo: duo),
    );

class _DuoHatch extends StatefulWidget {
  const _DuoHatch({required this.duo});

  final DuoPet duo;

  @override
  State<_DuoHatch> createState() => _DuoHatchState();
}

class _DuoHatchState extends State<_DuoHatch>
    with SingleTickerProviderStateMixin {
  static const _opensAt = .62;

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.value > 0 || _controller.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duo = widget.duo;
    final rarity = duo.rarity!;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: InkCard(
          key: const Key('duo-hatch'),
          radius: 26,
          elevation: 6,
          color: rarityColor(rarity),
          child: SingleChildScrollView(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final time = _controller.value;
                final open = time >= _opensAt;
                final after =
                    ((time - _opensAt) / (1 - _opensAt)).clamp(0.0, 1.0);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      open ? tr('Trứng nở rồi!') : tr('Rắc... rắc...'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 270,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.ink, width: 2.5),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (open)
                            Transform.scale(
                              scale:
                                  .7 + .3 * Curves.elasticOut.transform(after),
                              child: DuoPetArt(
                                petId: duo.petId,
                                days: duo.days,
                                happy: true,
                                full: true,
                                semanticLabel: tr(duo.species!),
                              ),
                            )
                          else
                            Transform.rotate(
                              angle: math.sin(time * 70) * time * .22,
                              // Larger, so turning shows no empty corners.
                              child: Transform.scale(
                                scale: 1.25,
                                child: const DuoPetArt(petId: null, days: 3),
                              ),
                            ),
                          if (open && after < .5)
                            ColoredBox(
                              color:
                                  Colors.white.withValues(alpha: 1 - after * 2),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Laid out from the start, so the box never jumps.
                    Opacity(
                      opacity: after,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: InkTag(
                              label: tr(rarity.label),
                              color: AppColors.softWhite,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr('{0} là {1}!', [duo.name, tr(duo.species!)]),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 14),
                          StickerButton(
                            key: const Key('duo-hatch-close'),
                            label: tr('Đón bé về'),
                            surfaceColor: AppColors.duoGreen,
                            minHeight: 50,
                            fontSize: 16,
                            expand: true,
                            onPressed:
                                open ? () => Navigator.of(context).pop() : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
