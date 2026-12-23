import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_stage.dart';
import '../../../../core/i18n/tr.dart';

class ArenaResultView extends ConsumerStatefulWidget {
  const ArenaResultView({super.key, required this.match});

  final ArenaMatch match;

  @override
  ConsumerState<ArenaResultView> createState() => _ArenaResultViewState();
}

class _ArenaResultViewState extends ConsumerState<ArenaResultView> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _celebrate();
  }

  @override
  void didUpdateWidget(ArenaResultView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match.outcome != widget.match.outcome) _celebrate();
  }

  void _celebrate() {
    if (widget.match.outcome != ArenaOutcome.win) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        _confetti.play();
      }
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _practiceAgain() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final next = await ref.read(arenaMatchesProvider.notifier).challenge();
      if (mounted) context.go('/solo-arena/${next.id}');
    } catch (error) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(content: Text(serverErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the lobby alive so a rematch reuses its operation ids.
    ref.watch(arenaMatchesProvider);
    final match = widget.match;
    final (title, detail) = arenaResultText(match);
    final correct = match.review.where((row) => row.isCorrect).length;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                tooltip: tr('Quay lại'),
                onPressed: () => context.go('/solo-arena'),
                icon: const Icon(Icons.arrow_back_rounded, size: 28),
              ),
            ),
            ArenaStage(
              height: 200,
              myLoadout: ref.watch(petLoadoutProvider),
              opponentLoadout: match.opponentLoadout,
              opponentName: match.opponentName,
              myMood: switch (match.outcome) {
                ArenaOutcome.win => PetMood.happy,
                ArenaOutcome.loss => PetMood.sad,
                _ => PetMood.calm,
              },
              opponentMood: switch (match.outcome) {
                ArenaOutcome.win => PetMood.sad,
                ArenaOutcome.loss => PetMood.happy,
                _ => PetMood.calm,
              },
            ),
            const SizedBox(height: 18),
            Text(
              title,
              key: const Key('arena-result-title'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            if (match.status != ArenaStatus.waiting)
              InkCard(
                child: Row(
                  children: [
                    Expanded(child: _ScoreColumn(tr('Bạn'), match.myScore)),
                    Container(width: 2, height: 48, color: AppColors.ink),
                    Expanded(
                      child: _ScoreColumn(
                        match.opponentName,
                        match.opponentScore,
                      ),
                    ),
                  ],
                ),
              ),
            if (match.bet > 0 && match.outcome != null) ...[
              const SizedBox(height: 12),
              InkCard(
                color: match.coinResult > 0
                    ? AppColors.yellow
                    : AppColors.softWhite,
                child: Text(
                  match.coinResult > 0
                      ? tr('Bạn thắng {0} xu vàng', [match.coinResult])
                      : match.coinResult < 0
                          ? tr('Bạn mất {0} xu vàng', [-match.coinResult])
                          : tr('Xu cược đã được hoàn lại'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (match.isPractice) ...[
              StickerButton(
                key: const Key('arena-again'),
                label: tr('Đấu tập lại'),
                minHeight: 54,
                fontSize: 17,
                expand: true,
                surfaceColor: AppColors.duoGreen,
                textColor: Colors.white,
                borderColor: AppColors.ink,
                onPressed: _busy ? null : _practiceAgain,
              ),
              const SizedBox(height: 14),
            ],
            StickerButton(
              label: tr('Về sảnh đấu'),
              minHeight: 50,
              fontSize: 16,
              expand: true,
              borderColor: AppColors.ink,
              onPressed: () => context.go('/solo-arena'),
            ),
            if (match.review.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                tr('Xem lại từ · đúng {0}/{1}', [correct, match.review.length]),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              for (final row in match.review) _ReviewRow(row: row),
            ],
          ],
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 14,
          gravity: .2,
          strokeWidth: 1.2,
          strokeColor: AppColors.ink,
          colors: const [
            AppColors.yellow,
            AppColors.coral,
            AppColors.mint,
            AppColors.blue,
            AppColors.lavender,
          ],
        ),
      ],
    );
  }
}

(String, String) arenaResultText(ArenaMatch match) {
  final name = match.opponentName;
  if (match.status == ArenaStatus.waiting) {
    return match.isHost
        ? (tr('Đã gửi lời thách đấu'), tr('Đang chờ {0} nhận lời.', [name]))
        : (
            tr('Lời thách đấu mới'),
            tr('{0} đang chờ bạn trả lời ở sảnh đấu.', [name])
          );
  }
  if (match.status == ArenaStatus.inProgress) {
    return (
      tr('Bạn đã hoàn thành!'),
      tr('Đang chờ {0} chơi xong để công bố kết quả.', [name])
    );
  }
  if (match.status == ArenaStatus.cancelled) {
    return switch (match.endReason) {
      'declined' => (
          tr('Lời thách đấu bị từ chối'),
          tr('Xu cược đã được hoàn lại.')
        ),
      'withdrawn' => (
          tr('Lời thách đấu đã hủy'),
          tr('Xu cược đã được hoàn lại.')
        ),
      _ => (tr('Trận đấu đã hết hạn'), tr('Xu cược đã được hoàn lại.')),
    };
  }
  if (match.endReason == 'forfeit') {
    return match.outcome == ArenaOutcome.win
        ? (
            tr('Bạn thắng!'),
            tr('{0} không hoàn thành trận đấu đúng hạn.', [name])
          )
        : (
            tr('Bạn thua mất rồi'),
            tr('Bạn không hoàn thành trận đấu đúng hạn.')
          );
  }
  return switch (match.outcome) {
    ArenaOutcome.win => (
        tr('Bạn thắng!'),
        tr('Phong độ tuyệt vời, giữ vững nhé.')
      ),
    ArenaOutcome.loss => (
        tr('Bạn thua mất rồi'),
        tr('Xem lại các từ bên dưới rồi thử lại nhé.')
      ),
    _ => (tr('Hòa nhau!'), tr('Hai bên ngang tài ngang sức.')),
  };
}

class _ScoreColumn extends StatelessWidget {
  const _ScoreColumn(this.name, this.score);
  final String name;
  final int? score;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              score == null ? '…' : '$score',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.row});
  final ArenaReview row;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: InkCard(
          elevation: 0,
          borderWidth: 1.8,
          color:
              row.isCorrect ? const Color(0xFFE9F8DC) : const Color(0xFFFFE9E3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                row.isCorrect ? Icons.check_rounded : Icons.close_rounded,
                color: AppColors.ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${row.prompt} = ${row.answer}',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (!row.isCorrect)
                      Text(
                        row.choice == null
                            ? tr('Bạn chưa kịp trả lời')
                            : tr('Bạn chọn: {0}', [row.choice]),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '+${row.points}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      );
}
