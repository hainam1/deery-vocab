import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/entry_pictures.dart';
import '../../../../shared/widgets/entry_tile.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../screens/solo_lobby_screen.dart' show arenaFriendsProvider;
import 'arena_games.dart';
import 'arena_setup.dart';
import 'challenge_sheet.dart';

/// Every arena game on Home, each against Robo Capy or a friend.
class HomeArenaCard extends ConsumerStatefulWidget {
  const HomeArenaCard({super.key});

  @override
  ConsumerState<HomeArenaCard> createState() => _HomeArenaCardState();
}

class _HomeArenaCardState extends ConsumerState<HomeArenaCard> {
  bool _busy = false;

  Future<void> _chooseOpponent(ArenaGame game) async {
    if (_busy) return;
    ref
        .read(arenaSetupProvider.notifier)
        .update((setup) => setup.forGame(game));
    final opponent = await showModalBottomSheet<_Opponent>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr(game.label),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Consumer(
                builder: (_, ref, __) => ArenaSetupPicker(
                  game: game,
                  value: ref.watch(arenaSetupProvider),
                  onChanged: (setup) =>
                      ref.read(arenaSetupProvider.notifier).state = setup,
                ),
              ),
              const SizedBox(height: 18),
              StickerButton(
                key: Key('home-arena-bot-${game.name}'),
                label: tr('Đấu với máy'),
                icon: const Icon(Icons.smart_toy_rounded),
                surfaceColor: AppColors.duoGreen,
                textColor: AppColors.ink,
                minHeight: 48,
                fontSize: 16,
                onPressed: () => Navigator.pop(sheet, _Opponent.bot),
              ),
              const SizedBox(height: 14),
              StickerButton(
                key: Key('home-arena-friend-${game.name}'),
                label: tr('Đấu với bạn'),
                icon: const Icon(Icons.group_rounded),
                surfaceColor: AppColors.yellow,
                textColor: AppColors.ink,
                minHeight: 48,
                fontSize: 16,
                onPressed: () => Navigator.pop(sheet, _Opponent.friend),
              ),
              const SizedBox(height: 14),
              StickerButton(
                key: Key('home-arena-own-${game.name}'),
                label: tr('Luyện với từ của tôi'),
                icon: const Icon(Icons.menu_book_rounded),
                surfaceColor: AppColors.softWhite,
                textColor: AppColors.ink,
                minHeight: 48,
                fontSize: 16,
                onPressed: () => Navigator.pop(sheet, _Opponent.ownWords),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || opponent == null) return;
    switch (opponent) {
      case _Opponent.bot:
        await _playBot(game);
      case _Opponent.friend:
        await _playFriend(game);
      case _Opponent.ownWords:
        context.push('/word-game/${game.name}');
    }
  }

  Future<void> _playBot(ArenaGame game) async {
    if (_busy) return;
    setState(() => _busy = true);
    // Keeps the controller alive until the match exists.
    final keepAlive = ref.listenManual(arenaMatchesProvider, (_, __) {});
    try {
      final match = await ref
          .read(arenaMatchesProvider.notifier)
          .challenge(game: game, setup: ref.read(arenaSetupProvider));
      if (mounted) context.push('/solo-arena/${match.id}');
    } catch (error) {
      if (mounted) _notify(serverErrorMessage(error));
    } finally {
      keepAlive.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playFriend(ArenaGame game) async {
    final friend = await showModalBottomSheet<ArenaFriend>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => const _FriendPicker(),
    );
    if (friend == null || !mounted) return;
    final match = await showChallengeSheet(context, friend, game: game);
    if (match != null && mounted) {
      context.push('/solo-arena/${match.id}');
    }
  }

  void _notify(String message) =>
      showTopNotification(context, SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => InkCard(
        key: const Key('home-arena'),
        radius: 22,
        borderWidth: 2.5,
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, box) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('Đấu trường từ vựng'),
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: box.maxWidth >= 620 ? 24 : 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                EntryGrid(
                  columns: EntryGrid.columnsFor(context, box.maxWidth),
                  tiles: [
                    for (final game in ArenaGame.playable)
                      EntryTile(
                        key: Key('home-arena-play-${game.name}'),
                        picture: arenaGamePicture(game),
                        ground: arenaGround,
                        title: tr(game.label),
                        semanticLabel: '${tr(game.label)}: ${tr('Chơi')}',
                        onTap: _busy ? null : () => _chooseOpponent(game),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                EntryGrid(
                  columns: 2,
                  tiles: [
                    EntryTile(
                      key: const Key('home-arena-class'),
                      picture: EntryPicture.classCup,
                      ground: arenaGround,
                      title: tr('Đại chiến lớp'),
                      onTap: () => context.push('/class'),
                    ),
                    EntryTile(
                      key: const Key('home-arena-open'),
                      picture: EntryPicture.matches,
                      ground: arenaGround,
                      title: tr('Trận đấu của tôi'),
                      onTap: () => context.push('/solo-arena'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
}

enum _Opponent { bot, friend, ownWords }

class _FriendPicker extends ConsumerWidget {
  const _FriendPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(arenaFriendsProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('Chọn bạn để đấu'),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 14),
            if (friends.isEmpty) ...[
              Text(
                tr('Kết bạn để thách đấu và cược xu với nhau.'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              StickerButton(
                label: tr('Tìm bạn'),
                minHeight: 50,
                fontSize: 16,
                expand: true,
                surfaceColor: AppColors.yellow,
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.pop(context);
                  router.go('/friends');
                },
              ),
            ],
            for (final friend in friends)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  key: Key('home-arena-pick-${friend.id}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.pop(context, friend),
                  child: InkCard(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        AppUserAvatar(avatarUrl: friend.avatarUrl, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            friend.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppColors.ink),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
