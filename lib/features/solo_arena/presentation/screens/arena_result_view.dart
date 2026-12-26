import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_stage.dart';
import '../widgets/challenge_sheet.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/word_reading.dart';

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
      final game = widget.match.game;
      final next = await ref.read(arenaMatchesProvider.notifier).challenge(
          game: ArenaGame.playable.contains(game) ? game : ArenaGame.quiz,
          setup: widget.match.setup);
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

  Future<void> _rematch(String friendId) async {
    final match = widget.match;
    final next = await showChallengeSheet(
      context,
      ArenaFriend(
        id: friendId,
        name: match.opponentName,
        avatarUrl: match.opponentAvatarUrl,
      ),
      game:
          ArenaGame.playable.contains(match.game) ? match.game : ArenaGame.quiz,
    );
    if (next != null && mounted) context.go('/solo-arena/${next.id}');
  }

  Future<void> _send(ArenaEmote emote) async {
    setState(() => _mine = (emote: emote, count: _feeling.count + 1));
    try {
      await ref.read(arenaGatewayProvider).sendEmote(widget.match.id, emote);
    } catch (error) {
      if (!mounted) return;
      showTopNotification(
        context,
        SnackBar(content: Text(serverErrorMessage(error))),
      );
    }
  }

  /// Shown at once, without waiting for the server.
  ArenaFeeling? _mine;
  ArenaFeeling get _feeling {
    final sent = widget.match.myFeeling;
    final mine = _mine;
    return mine != null && mine.count > sent.count ? mine : sent;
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
              child: AppBackButton(
                  onPressed: () => backToArenaLobby(context, ref)),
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
              myFeeling: _feeling,
              opponentFeeling: match.opponentFeeling,
            ),
            if (match.canEmote) ...[
              const SizedBox(height: 10),
              _EmoteBar(onSend: _send),
            ],
            const SizedBox(height: 16),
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
            if (match.status != ArenaStatus.cancelled)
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
                borderColor: AppColors.ink,
                onPressed: _busy ? null : _practiceAgain,
              ),
              const SizedBox(height: 14),
            ] else if (match.opponentId case final friendId?) ...[
              StickerButton(
                key: const Key('arena-rematch'),
                label: tr('Đấu lại'),
                minHeight: 54,
                fontSize: 17,
                expand: true,
                surfaceColor: AppColors.duoGreen,
                borderColor: AppColors.ink,
                onPressed: () => _rematch(friendId),
              ),
              const SizedBox(height: 14),
            ],
            StickerButton(
              label: tr('Về sảnh đấu'),
              minHeight: 50,
              fontSize: 16,
              expand: true,
              borderColor: AppColors.ink,
              onPressed: () => backToArenaLobby(context, ref),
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
              for (final row in match.review)
                _ReviewRow(row: row, game: match.game),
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
      'replaced' => (
          tr('Trận đấu đã dừng'),
          tr('Bạn đã bắt đầu một trận tập khác.')
        ),
      'no_show' => (
          tr('Trận đấu bị hủy'),
          tr('Chưa đủ hai người trong phòng nên không ai thắng, xu cược đã được hoàn lại.')
        ),
      'left' => (tr('Bạn đã rời trận'), tr('Trận này không tính kết quả.')),
      'closed' => (
          tr('Trận đấu đã đóng'),
          tr('Đấu trường vừa đổi luật nên trận cũ được đóng lại. Xu cược đã được hoàn lại.')
        ),
      'expired' when match.isHost && !match.isPractice && match.answered == 0 =>
        (
          tr('{0} chưa nhận lời', [name]),
          tr('Lời mời đã hết hạn. Rủ bạn ấy vào ứng dụng rồi mời lại nhé.')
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
  if (match.endReason == 'left' && match.outcome != ArenaOutcome.draw) {
    return match.outcome == ArenaOutcome.win
        ? (tr('Bạn thắng!'), tr('{0} đã rời trận.', [name]))
        : (tr('Bạn thua mất rồi'), tr('Bạn đã rời trận giữa chừng.'));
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

/// Feelings for the other player: a fixed set, so nothing can be written.
class _EmoteBar extends StatelessWidget {
  const _EmoteBar({required this.onSend});

  final ValueChanged<ArenaEmote> onSend;

  @override
  Widget build(BuildContext context) => InkCard(
        key: const Key('arena-emotes'),
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, box) {
                final count = ArenaEmote.values.length;
                // One row, or two of the same length: never one left alone.
                final columns = box.maxWidth >= count * 40 ? count : count ~/ 2;
                return Wrap(
                  children: [
                    for (final emote in ArenaEmote.values)
                      SizedBox(
                        width: (box.maxWidth / columns).floorToDouble(),
                        height: 48,
                        child: IconButton(
                          key: Key('arena-emote-${emote.name}'),
                          tooltip: tr(emote.label),
                          padding: EdgeInsets.zero,
                          onPressed: () => onSend(emote),
                          icon: ExcludeSemantics(
                            child: Text(
                              emote.symbol,
                              textScaler: TextScaler.noScaling,
                              style:
                                  const TextStyle(fontSize: 28, height: 1.15),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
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
  const _ReviewRow({required this.row, required this.game});
  final ArenaReview row;
  final ArenaGame game;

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
                      switch (game) {
                        ArenaGame.chain ||
                        ArenaGame.missing =>
                          '${row.prompt} → ${row.answer}',
                        ArenaGame.pairs => '${row.prompt}: ${row.answer}',
                        _ => '${row.prompt} = ${row.answer}',
                      },
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    for (final noun in row.plurals)
                      Text(
                        '${noun.word} · ${pluralLabel(noun.plural)}',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (!row.isCorrect)
                      Text(
                        [
                          if (row.shown case final shown?)
                            tr('Câu hỏi: “{0}”', [shown]),
                          switch (row.choice) {
                            null => tr('Bạn chưa kịp trả lời'),
                            final choice when row.shown == null =>
                              tr('Bạn chọn: {0}', [choice]),
                            'true' => tr('Bạn chọn: {0}', [tr('Đúng')]),
                            _ => tr('Bạn chọn: {0}', [tr('Sai')]),
                          },
                        ].join('\n'),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                row.points < 0 ? '−${-row.points}' : '+${row.points}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      );
}
