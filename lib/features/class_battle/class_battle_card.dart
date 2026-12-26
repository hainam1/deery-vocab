import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/share/share_picture.dart';
import '../pet_shop/presentation/art/pet_art.dart' show PetMood;
import '../pet_shop/presentation/widgets/pet_stage.dart';
import 'class_battle.dart';

const classGold = Color(0xFFFFC62E);

/// The story picture a class sends around to find more classmates and rivals.
class ClassBattleCard extends StatelessWidget {
  const ClassBattleCard({super.key, required this.team, required this.loadout});

  final ClassTeam team;
  final Map<String, String> loadout;

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w900,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: team.champion ? classGold : const Color(0xFFA9DCFB),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 18),
          child: Column(
            children: [
              Text(tr('Đại chiến lớp'), style: _text.copyWith(fontSize: 19)),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(team.name, style: _text.copyWith(fontSize: 50)),
              ),
              Text(
                team.school,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _text.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration:
                      BoxDecoration(borderRadius: BorderRadius.circular(26)),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  child: PetStage(
                    loadout: {...loadout, 'background': 'bg_champion'},
                    mood: PetMood.happy,
                    animate: false,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.softWhite,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.ink, width: 3),
                  boxShadow: const [
                    BoxShadow(color: AppColors.ink, offset: Offset(0, 5)),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      team.champion
                          ? tr('Vô địch tuần trước')
                          : team.rank == null
                              ? tr('Đang tập hợp đội hình')
                              : tr('Đang hạng {0}', [team.rank]),
                      textAlign: TextAlign.center,
                      style: _text.copyWith(fontSize: 22),
                    ),
                    if (team.code case final code?) ...[
                      const SizedBox(height: 4),
                      Text(
                        tr('Mã vào lớp: {0}', [code]),
                        style: _text.copyWith(fontSize: 18),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ShareSignature(invitation: tr('lớp cậu dám đua không?')),
            ],
          ),
        ),
      );
}
