import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../../../../core/i18n/tr.dart';

/// Returns the created match, or null when dismissed.
Future<ArenaMatch?> showChallengeSheet(
  BuildContext context,
  ArenaFriend friend,
) =>
    showModalBottomSheet<ArenaMatch>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cream,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _ChallengeSheet(friend: friend),
    );

class _ChallengeSheet extends ConsumerStatefulWidget {
  const _ChallengeSheet({required this.friend});
  final ArenaFriend friend;

  @override
  ConsumerState<_ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends ConsumerState<_ChallengeSheet> {
  int _bet = 0;
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final match = await ref
          .read(arenaMatchesProvider.notifier)
          .challenge(friendId: widget.friend.id, bet: _bet);
      if (mounted) Navigator.pop(context, match);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = serverErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep the controller alive while the sheet is open.
    ref.watch(arenaMatchesProvider);
    final balance = ref.watch(shopProvider).valueOrNull?.balance ?? 0;
    final max = (balance.clamp(0, arenaMaxBet) ~/ arenaBetStep) * arenaBetStep;
    final bet = _bet.clamp(0, max);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppUserAvatar(avatarUrl: widget.friend.avatarUrl, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('Thách đấu {0}', [widget.friend.name]),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            InkCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Mức cược'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (bet == 0)
                        Text(
                          tr('Đấu vui, không cược'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        )
                      else
                        CoinAmount(amount: bet, size: 18),
                    ],
                  ),
                  Slider(
                    key: const Key('arena-bet-slider'),
                    value: bet.toDouble(),
                    max: max == 0 ? 1 : max.toDouble(),
                    divisions: max == 0 ? 1 : max ~/ arenaBetStep,
                    label: '$bet',
                    activeColor: AppColors.duoOrange,
                    onChanged: max == 0 || _busy
                        ? null
                        : (value) => setState(() => _bet = value.round()),
                  ),
                  Text(
                    bet == 0
                        ? tr('Số dư của bạn: {0} xu vàng', [balance])
                        : tr(
                            'Hai bên cùng góp {0} xu, người thắng nhận {1} xu. Hòa thì hoàn lại.',
                            [bet, bet * 2]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.mutedInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB42318),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            StickerButton(
              key: const Key('arena-send-challenge'),
              label: tr('Gửi lời thách đấu'),
              minHeight: 54,
              fontSize: 17,
              expand: true,
              surfaceColor: AppColors.duoGreen,
              textColor: Colors.white,
              borderColor: AppColors.ink,
              onPressed: _busy ? null : _send,
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
