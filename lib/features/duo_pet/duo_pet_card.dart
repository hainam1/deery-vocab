import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/share/share_picture.dart';
import '../../shared/widgets/ink_card.dart';
import '../pet_shop/presentation/widgets/shop_item_tile.dart' show rarityColor;
import 'duo_pet_art.dart';
import 'duo_pet_models.dart';

/// The story picture of a shared pet.
class DuoPetCard extends StatelessWidget {
  const DuoPetCard({super.key, required this.duo});

  final DuoPet duo;

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w900,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.mint,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 30, 18, 18),
          child: Column(
            children: [
              Text(
                tr('{0} & {1} nuôi chung', [duo.me.name, duo.partner.name]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _text.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(duo.name, style: _text.copyWith(fontSize: 46)),
              ),
              if (duo.rarity case final rarity?) ...[
                const SizedBox(height: 6),
                InkTag(
                  label: '${tr(duo.species!)} · ${tr(rarity.label)}',
                  color: rarityColor(rarity),
                ),
              ],
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  child: DuoPetArt(
                    petId: duo.petId,
                    days: duo.days,
                    sulking: duo.sulking,
                    happy: true,
                    animate: false,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.ink, width: 3),
                  boxShadow: const [
                    BoxShadow(color: AppColors.ink, offset: Offset(0, 5)),
                  ],
                ),
                child: Text(
                  duo.sulking
                      ? tr('Đang dỗi vì thiếu một người!')
                      : tr('{0} ngày cùng học', [duo.days]),
                  textAlign: TextAlign.center,
                  style: _text.copyWith(fontSize: 23),
                ),
              ),
              const SizedBox(height: 16),
              ShareSignature(invitation: tr('nuôi chung không?')),
            ],
          ),
        ),
      );
}
