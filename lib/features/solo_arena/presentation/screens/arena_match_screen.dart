import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../providers/arena_duel_provider.dart';
import 'arena_battle_view.dart';
import 'arena_duel_view.dart';
import 'arena_result_view.dart';
import '../../../../core/i18n/tr.dart';

/// One address for a match: it plays while open and shows the result after.
class ArenaMatchScreen extends ConsumerWidget {
  const ArenaMatchScreen({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(arenaMatchProvider(matchId));
    var value = match.valueOrNull;
    if (value != null && !value.isPractice && !value.isOver) {
      final duel = arenaDuelProvider(matchId);
      ref.listen(duel.select((duel) => duel.result), (_, result) {
        if (result == null) return;
        // The full result comes with every answer to read again.
        ref.invalidate(arenaMatchProvider(matchId));
        ref.invalidate(arenaMatchesProvider);
        ref.read(shopProvider.notifier).refresh();
      });
      value = ref.watch(duel.select((duel) => duel.result)) ?? value;
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ref.invalidate(arenaMatchesProvider);
      },
      child: _screen(context, ref, match, value),
    );
  }

  Widget _screen(BuildContext context, WidgetRef ref,
      AsyncValue<ArenaMatch> match, ArenaMatch? value) {
    return GraphPaperScaffold(
      maxContentWidth: 720,
      body: SafeArea(
        child: value != null
            ? AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                child: value.isOver
                    ? ArenaResultView(
                        key: ValueKey('result-${value.id}'),
                        match: value,
                      )
                    : value.isPractice
                        ? ArenaBattleView(
                            key: ValueKey('battle-${value.id}'),
                            match: value,
                          )
                        : ArenaDuelView(
                            key: ValueKey('duel-${value.id}'),
                            match: value,
                          ),
              )
            : match.hasError
                ? InkMessage(
                    icon: Icons.sports_esports_outlined,
                    title: tr('Chưa mở được trận đấu'),
                    detail: serverErrorMessage(match.error!),
                    action: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StickerButton(
                          label: tr('Thử lại'),
                          minHeight: 48,
                          fontSize: 15,
                          surfaceColor: AppColors.yellow,
                          borderColor: AppColors.ink,
                          onPressed: () =>
                              ref.invalidate(arenaMatchProvider(matchId)),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => backToArenaLobby(context, ref),
                          child: Text(tr('Về sảnh đấu')),
                        ),
                      ],
                    ),
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
