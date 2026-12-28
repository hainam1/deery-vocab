import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/entry_pictures.dart';
import '../../../../shared/widgets/entry_tile.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../my_words/word_memory.dart';

/// Practice and the playful features in one place, so Home stays short. The
/// flashcards come first and fill a row of their own.
class HomeFunCard extends ConsumerWidget {
  const HomeFunCard({super.key});

  static const _tiles = [
    ('/challenge', 'Thách đấu bằng link', EntryPicture.link),
    ('/hunt', 'Săn từ mỗi ngày', EntryPicture.hunt),
    ('/duo', 'Nuôi chung thú cưng', EntryPicture.egg),
    ('/word-card', 'Thẻ ảnh', EntryPicture.wordCard),
    ('/quiz', 'Con giáp học kiểu gì?', EntryPicture.zodiac),
    ('/recap', 'Tổng kết tháng', EntryPicture.recap),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(wordsByNeedProvider).valueOrNull?.today.length ?? 0;
    return InkCard(
      key: const Key('home-fun'),
      radius: 22,
      borderWidth: 2.5,
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Góc vui'),
              style: TextStyle(
                color: AppColors.ink,
                fontSize: box.maxWidth >= 620 ? 24 : 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            EntryGrid(
              columns: 1,
              tiles: [
                EntryTile(
                  key: const Key('home-fun-flashcards'),
                  picture: EntryPicture.flashcards,
                  title: today > 0
                      ? tr('Flashcard · ôn hôm nay {0} từ', [today])
                      : tr('Flashcard'),
                  onTap: () => context.push('/flashcards'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            EntryGrid(
              columns: EntryGrid.columnsFor(context, box.maxWidth),
              tiles: [
                for (final (route, title, picture) in _tiles)
                  EntryTile(
                    key: Key('home-fun${route.replaceAll('/', '-')}'),
                    picture: picture,
                    title: tr(title),
                    onTap: () => context.push(route),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
