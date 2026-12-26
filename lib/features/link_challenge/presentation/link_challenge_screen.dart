import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../core/services/server_error_message.dart';
import '../../../shared/share/share_links.dart';
import '../../../shared/share/share_picture.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/graph_paper_background.dart';
import '../../../shared/widgets/ink_card.dart';
import '../../../shared/widgets/sticker_button.dart';
import '../../../shared/widgets/top_notification.dart';
import '../../language_profile/domain/entities/language_profile.dart';
import '../../pet_shop/presentation/art/pet_art.dart';
import '../../pet_shop/presentation/providers/shop_provider.dart';
import '../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../solo_arena/presentation/widgets/countdown_bar.dart';
import '../domain/link_challenge.dart';
import 'link_challenge_card.dart';
import 'link_challenge_provider.dart';

/// The page behind a shared link. Open to everyone, also without an account.
class LinkChallengeScreen extends ConsumerStatefulWidget {
  const LinkChallengeScreen({super.key, required this.code});

  final String code;

  @override
  ConsumerState<LinkChallengeScreen> createState() =>
      _LinkChallengeScreenState();
}

class _LinkChallengeScreenState extends ConsumerState<LinkChallengeScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 1));
  final _picture = GlobalKey();
  ChallengeGame? _game;
  bool _busy = false;
  bool _befriended = false;

  bool get _isSignedIn => ref.read(shopOwnerProvider) != null;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _notify(String message) =>
      showTopNotification(context, SnackBar(content: Text(message)));

  void _leave() => context.canPop()
      ? context.pop()
      : context.go(_isSignedIn ? '/home' : '/auth');

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final game =
          await ref.read(linkChallengeGatewayProvider).start(widget.code);
      if (game.attempt.isGuest) {
        await ref
            .read(visitorAttemptsProvider)
            .save(widget.code, game.attempt.id);
      }
      if (mounted) setState(() => _game = game);
    } catch (error) {
      if (mounted) {
        _notify(serverErrorMessage(error));
        ref.invalidate(linkChallengeProvider(widget.code));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finished(LinkChallenge link) {
    if (!mounted) return;
    final score = link.attempt?.score ?? 0;
    if (!link.isHost &&
        score > (link.hostScore ?? 0) &&
        !MediaQuery.disableAnimationsOf(context)) {
      _confetti.play();
    }
    ref.invalidate(linkChallengeProvider(widget.code));
    ref.invalidate(myLinkChallengesProvider);
    // The page reloads before the board leaves, so the start page never
    // flashes between them.
    unawaited(ref
        .read(linkChallengeProvider(widget.code).future)
        .then<void>((_) {}, onError: (_) {})
        .whenComplete(() {
      if (mounted) setState(() => _game = null);
    }));
  }

  Future<void> _befriend(String hostId) async {
    setState(() => _befriended = true);
    try {
      await ref.read(linkChallengeGatewayProvider).befriend(hostId);
      if (mounted) _notify(tr('Đã gửi lời mời kết bạn.'));
    } catch (error) {
      if (!mounted) return;
      setState(() => _befriended = false);
      _notify(serverErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = ref.watch(linkChallengeProvider(widget.code));
    final game = _game;
    final Widget body;
    if (game != null) {
      body = _Board(game: game, onFinished: _finished);
    } else if (link.valueOrNull case final value?) {
      final attempt = value.attempt;
      body = attempt != null && attempt.finished
          ? _result(value, attempt)
          : _invitation(value);
    } else if (link.hasError) {
      body = InkMessage(
        icon: Icons.link_off_rounded,
        title: serverErrorMessage(link.error!),
        action: StickerButton(
          label: tr('Thử lại'),
          surfaceColor: AppColors.yellow,
          minHeight: 48,
          fontSize: 15,
          onPressed: () => ref.invalidate(linkChallengeProvider(widget.code)),
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return GraphPaperScaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
                  child: Row(
                    children: [
                      AppBackButton(
                          key: const Key('link-challenge-back'),
                          onPressed: _leave),
                      Expanded(
                        child: Text(
                          tr('Thách đấu 60 giây'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: body),
              ],
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 24,
                gravity: .25,
                colors: const [
                  AppColors.yellow,
                  AppColors.coral,
                  AppColors.mint,
                  AppColors.blue,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _points(int score) =>
      MaterialLocalizations.of(context).formatDecimal(score);

  Widget _page(List<Widget> children, {double maxWidth = 520}) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );

  Widget _invitation(LinkChallenge link) {
    final waitingForHost = !link.isHost && link.hostScore == null;
    final closed = link.expired && link.attempt == null;
    final title = link.isHost
        ? tr('Chơi trước để lấy điểm khoe nào!')
        : waitingForHost
            ? tr('{0} chưa chơi xong. Quay lại sau một chút nhé!',
                [link.hostName])
            : tr('{0} được {1} điểm. Cậu dám không?',
                [link.hostName, _points(link.hostScore!)]);
    return _page([
      InkCard(
        radius: 24,
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 230,
              child: PetStage(
                loadout: link.hostLoadout,
                semanticLabel: tr('Thú cưng của {0}', [link.hostName]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    title,
                    key: const Key('link-challenge-title'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                        '{0} câu {1}, mức {2}, trong {3} giây. Trả lời càng nhanh điểm càng cao, tối đa 150 điểm một câu.',
                        [
                          link.questionCount,
                          languageInSentence(link.setup.language),
                          tr(link.setup.level.label).toLowerCase(),
                          link.seconds,
                        ]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.mutedInk,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (closed)
        Text(
          tr('Link này đã hết hạn sau 7 ngày.'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        )
      else
        StickerButton(
          key: const Key('link-challenge-start'),
          label: _busy ? tr('Đang chuẩn bị…') : tr('Bắt đầu 60 giây'),
          surfaceColor: AppColors.duoGreen,
          minHeight: 58,
          fontSize: 19,
          expand: true,
          onPressed: _busy || waitingForHost ? null : _start,
        ),
      if (!_isSignedIn && !closed) ...[
        const SizedBox(height: 10),
        Text(
          tr('Không cần đăng ký. Bạn sẽ hiện với một cái tên ngẫu nhiên.'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
      if (link.top.length > 1) ...[const SizedBox(height: 18), _board(link)],
    ]);
  }

  Widget _result(LinkChallenge link, ChallengeAttempt attempt) {
    final hostScore = link.hostScore ?? 0;
    final gap = attempt.score - hostScore;
    final verdict = link.isHost
        ? tr('Điểm của bạn đã sẵn sàng. Gửi link cho bạn bè đi!')
        : gap > 0
            ? tr('Cậu vượt {0} {1} điểm!', [link.hostName, _points(gap)])
            : gap == 0
                ? tr('Bằng điểm {0} luôn!', [link.hostName])
                : tr('Còn kém {0} {1} điểm.', [link.hostName, _points(-gap)]);
    final loadout = _isSignedIn
        ? ref.watch(petLoadoutProvider)
        : const {'pet': 'pet_hamster', 'background': 'bg_meadow'};
    final outcome = [
      InkCard(
        key: const Key('link-challenge-result'),
        color: gap >= 0 ? AppColors.mint : AppColors.paleGold,
        radius: 24,
        child: Row(
          children: [
            SizedBox(
              width: 116,
              height: 128,
              child: PetStage(
                loadout: loadout,
                mood: gap >= 0 ? PetMood.happy : PetMood.sad,
                showBackground: false,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tr('{0} điểm', [_points(attempt.score)]),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    tr('Đúng {0}/{1} câu',
                        [attempt.correct, link.questionCount]),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    verdict,
                    key: const Key('link-challenge-verdict'),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (!_isSignedIn) ...[
        InkCard(
          color: AppColors.yellow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Đăng ký miễn phí để giữ điểm này và nhận bé Hamster Má Phính về nuôi.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              StickerButton(
                key: const Key('link-challenge-sign-up'),
                label: tr('Giữ điểm và nhận thú cưng'),
                surfaceColor: AppColors.duoGreen,
                minHeight: 52,
                fontSize: 16,
                expand: true,
                onPressed: () => context.go('/auth?mode=signup'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ] else if (!link.isHost && link.hostId != null) ...[
        Row(
          children: [
            Expanded(
              child: StickerButton(
                key: const Key('link-challenge-befriend'),
                label: tr('Kết bạn với {0}', [link.hostName]),
                surfaceColor: AppColors.mint,
                minHeight: 50,
                fontSize: 14,
                expand: true,
                onPressed: _befriended ? null : () => _befriend(link.hostId!),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StickerButton(
                key: const Key('link-challenge-own'),
                label: tr('Tạo link của tớ'),
                surfaceColor: AppColors.yellow,
                minHeight: 50,
                fontSize: 14,
                expand: true,
                onPressed: () => context.go('/challenge'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      _board(link),
    ];
    final share = [
      Center(
        child: SizedBox(
          width: 300,
          child: InkCard(
            radius: 22,
            padding: EdgeInsets.zero,
            clip: true,
            elevation: 5,
            child: SharePicture(
              boundary: _picture,
              child: LinkChallengeCard(
                score: attempt.score,
                loadout: loadout,
                seconds: link.seconds,
                questionCount: link.questionCount,
                language: link.setup.language,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      ShareButtons(
        boundary: _picture,
        fileName: 'deery-${link.code}.png',
        text: tr(
            'Tớ được {0} điểm, cậu dám không? 60 giây, mở link là chơi luôn.',
            [_points(attempt.score)]),
        link: publicLink(challengeRoute(link.code)),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 860
          ? _page([...outcome, const SizedBox(height: 18), ...share])
          : _page(
              [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _column(outcome)),
                    const SizedBox(width: 28),
                    Expanded(flex: 4, child: _column(share)),
                  ],
                ),
              ],
              maxWidth: 960,
            ),
    );
  }

  Widget _column(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );

  Widget _board(LinkChallenge link) => InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Bảng điểm của link này'),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            for (final (index, player) in link.top.indexed)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: player.isMe ? AppColors.yellow : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Text('${index + 1}', style: _rowStyle),
                    ),
                    Expanded(
                      child: Text(
                        player.isMe
                            ? tr('{0} (bạn)', [player.label])
                            : player.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _rowStyle,
                      ),
                    ),
                    if (player.isHost)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.flag_rounded,
                            size: 18, color: AppColors.orangeText),
                      ),
                    Text(_points(player.score), style: _rowStyle),
                  ],
                ),
              ),
            if (link.attempt != null && link.rank > link.top.length)
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 12),
                child: Text(tr('Bạn đang đứng thứ {0}.', [link.rank]),
                    style: _rowStyle),
              ),
          ],
        ),
      );

  static const _rowStyle = TextStyle(
    color: AppColors.ink,
    fontSize: 15,
    fontWeight: FontWeight.w800,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Ten questions on one shared clock.
class _Board extends ConsumerStatefulWidget {
  const _Board({required this.game, required this.onFinished});

  final ChallengeGame game;
  final ValueChanged<LinkChallenge> onFinished;

  @override
  ConsumerState<_Board> createState() => _BoardState();
}

class _BoardState extends ConsumerState<_Board> {
  static const _colors = [
    AppColors.yellow,
    AppColors.mint,
    AppColors.pink,
    Color(0xFFB9E4FF),
  ];

  late int _index = widget.game.attempt.answered;
  late int _score = widget.game.attempt.score;
  int? _choice;
  ChallengeVerdict? _verdict;
  Object? _error;
  bool _timeUp = false;
  bool _closing = false;

  Future<void> _answer(int choice) async {
    if (_choice != null || _timeUp) return;
    setState(() {
      _choice = choice;
      _error = null;
    });
    final question = widget.game.questions[_index];
    try {
      final verdict = await ref
          .read(linkChallengeGatewayProvider)
          .answer(widget.game.attempt.id, question.position, choice);
      if (!mounted) return;
      if (!verdict.accepted) {
        await _close();
        return;
      }
      verdict.isCorrect
          ? HapticFeedback.lightImpact()
          : HapticFeedback.heavyImpact();
      setState(() {
        _verdict = verdict;
        _score = verdict.attempt.score;
      });
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted) return;
      if (_timeUp || _index + 1 >= widget.game.questions.length) {
        await _close();
        return;
      }
      setState(() {
        _index++;
        _choice = null;
        _verdict = null;
      });
    } catch (error) {
      // The same answer can be sent again; the server keeps the first one.
      if (mounted) {
        setState(() {
          _error = error;
          _choice = null;
        });
      }
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    try {
      final link = await ref
          .read(linkChallengeGatewayProvider)
          .finish(widget.game.attempt.id);
      widget.onFinished(link);
    } catch (error) {
      _closing = false;
      if (mounted) setState(() => _error = error);
    }
  }

  void _onTimeUp() {
    setState(() => _timeUp = true);
    // An answer on its way is still allowed to arrive.
    if (_choice == null) unawaited(_close());
  }

  @override
  void initState() {
    super.initState();
    if (_index >= widget.game.questions.length) unawaited(_close());
  }

  @override
  Widget build(BuildContext context) {
    final questions = widget.game.questions;
    final question = questions[_index.clamp(0, questions.length - 1)];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CountdownBar(
                remaining: widget.game.remaining,
                full: const Duration(seconds: 60),
                running: !_timeUp,
                onExpired: _onTimeUp,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  InkTag(
                    label: tr(
                        'Câu {0}/{1}', [question.position, questions.length]),
                  ),
                  Expanded(
                    child: Text(
                      (_verdict?.points ?? 0) > 0 ? '+${_verdict!.points}' : '',
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF2E7D00),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  InkTag(
                    label: tr('{0} điểm', [
                      MaterialLocalizations.of(context).formatDecimal(_score),
                    ]),
                    icon: Icons.bolt_rounded,
                    color: AppColors.yellow,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              InkCard(
                radius: 24,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 34),
                child: Text(
                  question.prompt,
                  key: const Key('link-challenge-prompt'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (final (choice, option) in question.options.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: StickerButton(
                    key: Key('link-challenge-option-$choice'),
                    label: option,
                    icon: _iconFor(choice),
                    surfaceColor: _colorFor(choice),
                    minHeight: 58,
                    fontSize: 18,
                    expand: true,
                    onPressed: _timeUp ? null : () => _answer(choice),
                  ),
                ),
              if (_error != null) ...[
                Text(
                  serverErrorMessage(_error!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB42318),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (_timeUp) ...[
                  const SizedBox(height: 10),
                  StickerButton(
                    key: const Key('link-challenge-see-result'),
                    label: tr('Xem kết quả'),
                    surfaceColor: AppColors.yellow,
                    minHeight: 48,
                    fontSize: 15,
                    expand: true,
                    onPressed: _close,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _colorFor(int choice) {
    final verdict = _verdict;
    if (verdict == null) return _colors[choice];
    if (choice == verdict.correctIndex) return AppColors.lime;
    if (choice == _choice) return AppColors.coral;
    return AppColors.softWhite;
  }

  Widget? _iconFor(int choice) {
    final verdict = _verdict;
    if (verdict == null) return null;
    if (choice == verdict.correctIndex) {
      return const Icon(Icons.check_circle_rounded, size: 22);
    }
    if (choice == _choice) return const Icon(Icons.cancel_rounded, size: 22);
    return null;
  }
}
