import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/share/share_picture.dart';
import '../pet_shop/presentation/art/pet_art.dart' show PetMood;
import '../pet_shop/presentation/widgets/pet_stage.dart';
import 'monthly_recap.dart';

const _text = TextStyle(
  color: AppColors.ink,
  fontFamily: 'Nunito',
  fontWeight: FontWeight.w900,
  height: 1.15,
);

/// One story picture: a small line, a huge fact, art, and a closing line.
class _Slide extends StatelessWidget {
  const _Slide({
    required this.color,
    required this.month,
    required this.over,
    required this.fact,
    required this.under,
    required this.art,
  });

  final Color color;
  final String month;
  final String over;
  final String fact;
  final String under;
  final Widget art;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: color,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  month,
                  style: _text.copyWith(color: Colors.white, fontSize: 15),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                over,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: _text.copyWith(fontSize: 21),
              ),
              SizedBox(
                height: 84,
                child: FittedBox(
                  child: Text(fact, style: _text.copyWith(fontSize: 70)),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.softWhite,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  child: art,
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
                child: Text(
                  under,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _text.copyWith(fontSize: 18),
                ),
              ),
              const SizedBox(height: 14),
              ShareSignature(invitation: tr('tháng của cậu thế nào?')),
            ],
          ),
        ),
      );
}

/// The pictures of a month, only for what really happened. Friends appear by
/// name at most, never with their photo.
List<Widget> recapSlides({
  required MonthlyRecap recap,
  required RecapThing? thing,
  required DateTime month,
  required Map<String, String> loadout,
}) {
  final label = tr('Tháng {0}/{1}', [month.month, month.year]);
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  Widget pet(PetMood mood, [Map<String, String> extra = const {}]) => PetStage(
        loadout: {...loadout, ...extra},
        mood: mood,
        animate: false,
      );
  return [
    if (recap.words > 0)
      _Slide(
        color: AppColors.yellow,
        month: label,
        over: tr('Tớ đã học'),
        fact: tr('{0} từ', [recap.words]),
        art: pet(PetMood.happy),
        under: recap.bestDay == null
            ? tr('{0} bài học', [recap.lessons])
            : tr('Đỉnh nhất là ngày {0}/{1}: {2} từ!', [
                recap.bestDay!.day.day,
                recap.bestDay!.day.month,
                recap.bestDay!.words,
              ]),
      ),
    if (recap.studyDays > 0)
      _Slide(
        color: AppColors.mint,
        month: label,
        over: tr('Chăm chỉ được'),
        fact: '${recap.studyDays}/$daysInMonth',
        art: Padding(
          padding: const EdgeInsets.all(18),
          child: _DayDots(days: daysInMonth, studied: recap.studyDays),
        ),
        under: switch (recap.studyDays / daysInMonth) {
          >= .8 => tr('Siêu nhân có thật, và đang học từ vựng.'),
          >= .4 => tr('Đều như vắt chanh, chỉ thiếu chút đường.'),
          _ => tr('Ít nhưng chất. Tháng sau tính tiếp!'),
        },
      ),
    if (thing != null)
      _Slide(
        color: AppColors.lavender,
        month: label,
        over: tr('Thứ tớ chụp nhiều nhất'),
        fact: thing.word,
        art: thing.picture == null
            ? pet(PetMood.happy)
            : RawImage(image: thing.picture, fit: BoxFit.cover),
        under: [
          if (thing.meaning.isNotEmpty) thing.meaning,
          tr('có mặt trong {0} trên {1} ảnh', [thing.photos, thing.allPhotos]),
        ].join(' · '),
      ),
    if (recap.rival case final rival?)
      _Slide(
        color: AppColors.coral,
        month: label,
        over: tr('Đối thủ tớ hay thua nhất'),
        fact: rival.name,
        art: pet(PetMood.sad),
        under: rival.won == 0
            ? tr('Thua {0} trận, chưa gỡ được trận nào. Đợi đấy!', [rival.lost])
            : tr('Thua {0}, thắng {1}. Tháng sau đòi lại hết!',
                [rival.lost, rival.won]),
      )
    else if (recap.wins > 0)
      _Slide(
        color: AppColors.coral,
        month: label,
        over: tr('Đấu với bạn bè'),
        fact: tr('{0} trận thắng', [recap.wins]),
        art: pet(PetMood.happy, const {'head': 'acc_crown'}),
        under: tr('Chưa thua ai lần nào. Ai dám?'),
      ),
    if (!recap.isEmpty)
      _Slide(
        color: const Color(0xFFA9DCFB),
        month: label,
        over: tr('Cả tháng gói lại'),
        fact: tr('{0} xu', [recap.coins]),
        art: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: FittedBox(
            child: SizedBox(
              width: 280,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (name, value) in [
                    (tr('Từ đã học'), '${recap.words}'),
                    (tr('Bài học'), '${recap.lessons}'),
                    (tr('Ngày học'), '${recap.studyDays}/$daysInMonth'),
                    (
                      tr('Đấu bạn bè'),
                      tr('{0} thắng, {1} thua', [recap.wins, recap.losses])
                    ),
                    (tr('Lần săn từ'), '${recap.hunts}'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Expanded(
                            child:
                                Text(name, style: _text.copyWith(fontSize: 16)),
                          ),
                          Text(value, style: _text.copyWith(fontSize: 18)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        under: tr('Xu là quà học tập, tự tay kiếm hết đấy.'),
      ),
  ];
}

class _DayDots extends StatelessWidget {
  const _DayDots({required this.days, required this.studied});

  final int days;
  final int studied;

  @override
  Widget build(BuildContext context) => FittedBox(
        child: SizedBox(
          width: 7 * 34,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < days; i++)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color:
                        i < studied ? AppColors.duoGreen : AppColors.paleGold,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: i < studied
                      ? const Icon(Icons.check_rounded,
                          size: 18, color: AppColors.ink)
                      : null,
                ),
            ],
          ),
        ),
      );
}
