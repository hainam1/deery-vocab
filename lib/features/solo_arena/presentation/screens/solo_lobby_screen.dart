import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../friends/presentation/providers/accepted_friends_provider.dart';
import '../../../friends/presentation/providers/friends_provider.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_games.dart';
import '../widgets/arena_setup.dart';
import '../widgets/challenge_sheet.dart';
import '../../../../core/i18n/tr.dart';

/// Friends that can be challenged; empty when the friends service is off.
final arenaFriendsProvider = Provider.autoDispose<List<ArenaFriend>>((ref) {
  final owner = ref.watch(friendsOwnerProvider);
  if (owner == null) return const [];
  return [
    for (final friend in ref.watch(acceptedFriendsProvider(owner)).items)
      ArenaFriend(
        id: friend.profile.id,
        name: friend.profile.displayName.trim().isEmpty
            ? '@${friend.profile.username}'
            : friend.profile.displayName,
        avatarUrl: friend.profile.avatarUrl,
      ),
  ];
});

class SoloLobbyScreen extends ConsumerStatefulWidget {
  const SoloLobbyScreen({super.key, this.friend});

  /// Opens the challenge sheet for this friend straight away.
  final ArenaFriend? friend;

  @override
  ConsumerState<SoloLobbyScreen> createState() => _SoloLobbyScreenState();
}

class _SoloLobbyScreenState extends ConsumerState<SoloLobbyScreen> {
  String? _busyId;
  ArenaGame _game = ArenaGame.quiz;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(shopProvider).hasValue) {
        ref.read(shopProvider.notifier).refresh();
      }
      final friend = widget.friend;
      if (friend != null) _challenge(friend);
    });
  }

  Future<void> _challenge(ArenaFriend friend) async {
    final match = await showChallengeSheet(context, friend, game: _game);
    if (match != null && mounted) {
      context.push('/solo-arena/${match.id}');
    }
  }

  Future<void> _run(String id, Future<void> Function() action) async {
    if (_busyId != null) return;
    setState(() => _busyId = id);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(content: Text(serverErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = ref.watch(arenaMatchesProvider);
    final controller = ref.read(arenaMatchesProvider.notifier);
    final friends = ref.watch(arenaFriendsProvider);
    final all = matches.valueOrNull ?? const <ArenaMatch>[];
    final open = all.where((match) => !match.isOver).toList()
      ..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final history = all.where((match) => match.isOver).toList();
    final setup = ref.watch(arenaSetupProvider);
    final balance = ref.watch(shopProvider).valueOrNull?.balance;

    // Leaving a match opens this page with nothing below it. The back button of
    // the phone would close the app there.
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/home');
      },
      child: GraphPaperScaffold(
        maxContentWidth: 760,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              key: const Key('arena-lobby'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        tr('Đấu trường từ vựng'),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (balance != null) CoinAmount(amount: balance, size: 17),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 200,
                  child: InkCard(
                    padding: EdgeInsets.zero,
                    radius: 22,
                    borderWidth: 2.5,
                    clip: true,
                    child: PetStage(loadout: ref.watch(petLoadoutProvider)),
                  ),
                ),
                // Above the choices for a new match: an invite waits for an answer.
                if (open.isNotEmpty) ...[
                  _Heading(tr('Đang diễn ra')),
                  for (final match in open)
                    _MatchTile(
                      match: match,
                      busy: _busyId != null,
                      onOpen: () => context.push('/solo-arena/${match.id}'),
                      onAccept: () => _run(match.id, () async {
                        final next =
                            await controller.respond(match, accept: true);
                        if (context.mounted) {
                          context.push('/solo-arena/${next.id}');
                        }
                      }),
                      onDecline: () => _run(
                        match.id,
                        () => controller.respond(match, accept: false),
                      ),
                      onCancel: () =>
                          _run(match.id, () => controller.leave(match)),
                    ),
                ],
                const SizedBox(height: 16),
                ArenaSetupPicker(
                  value: setup,
                  onChanged: (next) {
                    ref.read(arenaSetupProvider.notifier).state = next;
                    if (!_game.availableIn(next.language)) {
                      setState(() => _game = ArenaGame.quiz);
                    }
                  },
                ),
                _Heading(tr('Chọn trò chơi'), top: 18),
                ArenaGamePicker(
                  value: _game,
                  language: setup.language,
                  onChanged: (game) => setState(() => _game = game),
                ),
                const SizedBox(height: 14),
                StickerButton(
                  key: const Key('arena-practice'),
                  label: tr('Đấu tập với Capy máy'),
                  minHeight: 54,
                  fontSize: 17,
                  expand: true,
                  surfaceColor: AppColors.duoGreen,
                  borderColor: AppColors.ink,
                  onPressed: _busyId != null
                      ? null
                      : () => _run('practice', () async {
                            final match = await controller.challenge(
                                game: _game, setup: setup);
                            if (context.mounted) {
                              context.push('/solo-arena/${match.id}');
                            }
                          }),
                ),
                if (matches.hasError && !matches.hasValue) ...[
                  const SizedBox(height: 18),
                  InkCard(
                    color: const Color(0xFFFFE1DA),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            serverErrorMessage(matches.error!),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(arenaMatchesProvider),
                          child: Text(tr('Thử lại')),
                        ),
                      ],
                    ),
                  ),
                ],
                _Heading(tr('Thách đấu bạn bè')),
                if (friends.isEmpty)
                  InkCard(
                    elevation: 0,
                    color: AppColors.paleGold,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr('Kết bạn để thách đấu và cược xu với nhau.'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/friends'),
                          child: Text(tr('Tìm bạn')),
                        ),
                      ],
                    ),
                  )
                else
                  for (final friend in friends)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkCard(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            AppUserAvatar(
                                avatarUrl: friend.avatarUrl, size: 44),
                            const SizedBox(width: 10),
                            Expanded(child: _Name(friend.name)),
                            StickerButton(
                              key: Key('arena-challenge-${friend.id}'),
                              label: tr('Thách đấu'),
                              minHeight: 48,
                              fontSize: 14,
                              surfaceColor: AppColors.yellow,
                              borderColor: AppColors.ink,
                              onPressed: () => _challenge(friend),
                            ),
                          ],
                        ),
                      ),
                    ),
                if (history.isNotEmpty) ...[
                  _Heading(tr('Trận đã đấu')),
                  for (final match in history)
                    _MatchTile(
                      match: match,
                      busy: false,
                      onOpen: () => context.push('/solo-arena/${match.id}'),
                    ),
                ],
                const SizedBox(height: 28),
                // The licences of the word lists ask for this credit.
                Text(
                  '${tr('Từ vựng đấu trường')}\n${tr('Nguồn: Wiktionary, CEFR-J Wordlist và FrequencyWords.')}',
                  key: const Key('arena-word-sources'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static int _rank(ArenaMatch match) => match.isInvite
      ? 0
      : match.canPlay
          ? 1
          : 2;
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.top = 24});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
}

class _Name extends StatelessWidget {
  const _Name(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      );
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({
    required this.match,
    required this.busy,
    required this.onOpen,
    this.onAccept,
    this.onDecline,
    this.onCancel,
  });

  final ArenaMatch match;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final status = match.isInvite
        ? tr('Muốn thách đấu bạn')
        : switch (match.status) {
            ArenaStatus.waiting => tr('Đang chờ nhận lời'),
            ArenaStatus.inProgress =>
              tr('Câu {0}/{1}', [match.answered, match.questionCount]),
            ArenaStatus.completed => switch (match.outcome) {
                ArenaOutcome.win => tr('Thắng'),
                ArenaOutcome.loss => tr('Thua'),
                _ => tr('Hòa'),
              },
            ArenaStatus.cancelled => tr('Đã hủy'),
          };
    final color = match.isInvite
        ? AppColors.yellow
        : switch (match.outcome) {
            ArenaOutcome.win => const Color(0xFFDDF6C6),
            _ => AppColors.softWhite,
          };
    final actions = <Widget>[
      if (match.isInvite) ...[
        TextButton(
          key: Key('arena-decline-${match.id}'),
          onPressed: busy ? null : onDecline,
          child: Text(tr('Từ chối')),
        ),
        StickerButton(
          key: Key('arena-accept-${match.id}'),
          label: tr('Nhận lời'),
          minHeight: 48,
          fontSize: 14,
          surfaceColor: AppColors.duoGreen,
          borderColor: AppColors.ink,
          onPressed: busy ? null : onAccept,
        ),
      ] else if (match.status == ArenaStatus.waiting)
        TextButton(
          onPressed: busy ? null : onCancel,
          child: Text(tr('Hủy')),
        )
      else if (match.canPlay)
        StickerButton(
          label: tr('Vào đấu'),
          minHeight: 48,
          fontSize: 14,
          surfaceColor: AppColors.duoGreen,
          borderColor: AppColors.ink,
          onPressed: onOpen,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        key: Key('arena-match-${match.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: match.isInvite ? null : onOpen,
        child: InkCard(
          color: color,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: ExcludeSemantics(
                      child: PetStage(
                        loadout: match.opponentLoadout,
                        showBackground: false,
                        animate: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Name(match.opponentName),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              status,
                              style: const TextStyle(
                                color: AppColors.mutedInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            InkTag(
                              label: tr(match.game.label),
                              icon: arenaGameIcon(match.game),
                            ),
                            InkTag(
                              label:
                                  '${languageLabel(match.setup.language)} · ${tr(match.setup.level.label)}',
                              color: arenaLevelColor(match.setup.level),
                            ),
                            if (match.opponentScore != null)
                              Text(
                                '${match.myScore} – ${match.opponentScore}',
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            if (match.bet > 0)
                              CoinAmount(amount: match.bet, size: 13),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (actions.isEmpty)
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.ink),
                ],
              ),
              // Below the text: labels are much longer in some languages.
              if (actions.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: actions,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
