import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../providers/arena_provider.dart';
import 'arena_battle_view.dart';
import 'arena_result_view.dart';
import '../../../../core/i18n/tr.dart';

/// One address for a match: it plays while open and shows the result after.
class ArenaMatchScreen extends ConsumerWidget {
  const ArenaMatchScreen({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(arenaMatchProvider(matchId));
    final value = match.valueOrNull;
    return GraphPaperScaffold(
      maxContentWidth: 720,
      body: SafeArea(
        child: value != null
            ? AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                child: value.canPlay
                    ? ArenaBattleView(
                        key: ValueKey('battle-${value.id}'),
                        match: value,
                      )
                    : ArenaResultView(
                        key: ValueKey('result-${value.id}'),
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
                          onPressed: () => context.go('/solo-arena'),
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
