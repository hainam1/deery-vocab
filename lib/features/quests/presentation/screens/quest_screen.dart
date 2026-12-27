import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/navigation/popup_box.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/quest_models.dart';
import '../providers/quest_provider.dart';
import '../widgets/journey_chapter.dart';
import '../widgets/quest_card.dart';
import '../widgets/quest_chest.dart';
import '../widgets/quest_claim.dart';

enum _Tab {
  today('Hôm nay'),
  journey('Hành trình'),
  achievements('Thành tựu');

  const _Tab(this.label);
  final String label;

  int ready(QuestBoard board) => switch (this) {
        today => board.ready(QuestBoardKind.daily) +
            board.ready(QuestBoardKind.weekly),
        journey => board.ready(QuestBoardKind.journey),
        achievements => board.ready(QuestBoardKind.achievement),
      };
}

class QuestScreen extends ConsumerStatefulWidget {
  const QuestScreen({super.key, this.startsWithJourney = false});

  final bool startsWithJourney;

  @override
  ConsumerState<QuestScreen> createState() => _QuestScreenState();
}

class _QuestScreenState extends ConsumerState<QuestScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 1));
  late final Timer _clock;
  late _Tab _tab = widget.startsWithJourney ? _Tab.journey : _Tab.today;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(questProvider).hasValue) {
        ref.read(questProvider.notifier).refresh();
      }
    });
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final board = ref.read(questProvider).valueOrNull;
      // A new day replaces the list while the screen stays open.
      if (board != null && DateTime.now().isAfter(board.dayEndsAt)) {
        ref.read(questProvider.notifier).refresh();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _claim(Quest quest) async {
    if (_busy) return;
    setState(() => _busy = true);
    await claimQuest(
      context,
      ref,
      quest,
      onPaid: () {
        if (!MediaQuery.disableAnimationsOf(context)) _confetti.play();
        // The dialog may stay open for a while; other rewards stay tappable.
        setState(() => _busy = false);
      },
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(Quest quest) async {
    final route = quest.route;
    if (route == null) return;
    if (route == '/home' || route == '/pet-shop') {
      context.go(route);
      return;
    }
    await openFromPopupBox(context, route);
    if (mounted) await ref.read(questProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final quests = ref.watch(questProvider);
    final board = quests.valueOrNull;
    final balance =
        ref.watch(shopProvider.select((shop) => shop.valueOrNull?.balance));
    return GraphPaperScaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 8),
                  child: Row(
                    children: [
                      AppBackButton(key: const Key('quest-back')),
                      Expanded(
                        child: Text(
                          tr('Nhiệm vụ'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (balance != null)
                        InkCard(
                          color: AppColors.yellow,
                          radius: 999,
                          borderWidth: 2,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          child: CoinAmount(amount: balance, size: 17),
                        ),
                    ],
                  ),
                ),
                if (board != null)
                  Align(alignment: Alignment.centerLeft, child: _tabs(board)),
                Expanded(
                  child: board != null
                      ? RefreshIndicator(
                          onRefresh: ref.read(questProvider.notifier).refresh,
                          child: _body(board),
                        )
                      : quests.hasError
                          ? InkMessage(
                              icon: Icons.flag_outlined,
                              title: tr('Chưa mở được nhiệm vụ'),
                              detail: serverErrorMessage(quests.error!),
                              action: StickerButton(
                                label: tr('Thử lại'),
                                minHeight: 48,
                                fontSize: 15,
                                surfaceColor: AppColors.yellow,
                                borderColor: AppColors.ink,
                                onPressed: () => ref.invalidate(questProvider),
                              ),
                            )
                          : const Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 20,
                maxBlastForce: 20,
                minBlastForce: 6,
                gravity: .25,
                colors: const [
                  AppColors.yellow,
                  AppColors.coral,
                  AppColors.mint,
                  AppColors.blue,
                  AppColors.lavender,
                ],
                strokeWidth: 1.2,
                strokeColor: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs(QuestBoard board) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
        child: Row(
          children: [
            for (final tab in _Tab.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Semantics(
                  button: true,
                  selected: tab == _tab,
                  child: InkWell(
                    key: Key('quest-tab-${tab.name}'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _tab = tab),
                    child: InkCard(
                      radius: 999,
                      borderWidth: 2,
                      elevation: tab == _tab ? 3 : 0,
                      color: tab == _tab ? AppColors.mint : AppColors.softWhite,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tr(tab.label),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (tab.ready(board) > 0) ...[
                            const SizedBox(width: 6),
                            CircleAvatar(
                              radius: 10,
                              backgroundColor: AppColors.coral,
                              child: Text(
                                '${tab.ready(board)}',
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _body(QuestBoard board) {
    final children = switch (_tab) {
      _Tab.today => [
          if (board.invites.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                tr('Phần thưởng lớn'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            for (final quest in board.invites) _card(quest),
            const SizedBox(height: 14),
          ],
          if (board.coinRate < 100) _TaperNote(rate: board.coinRate),
          ..._period(board, QuestBoardKind.daily, tr('Hôm nay'),
              _timeLeft(board.dayEndsAt)),
          const SizedBox(height: 14),
          ..._period(board, QuestBoardKind.weekly, tr('Tuần này'),
              _timeLeft(board.weekEndsAt)),
        ],
      _Tab.journey => _journey(board),
      _Tab.achievements => [
          for (final quest in _sorted(board.on(QuestBoardKind.achievement)))
            _card(quest),
        ],
    };
    return ListView.builder(
      key: PageStorageKey('quest-list-${_tab.name}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      itemCount: children.length,
      itemBuilder: (_, index) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: children[index],
        ),
      ),
    );
  }

  /// Rewards first, finished quests last; the server order breaks ties.
  List<Quest> _sorted(Iterable<Quest> quests) => [
        ...quests.where((quest) => quest.ready),
        ...quests.where((quest) => !quest.ready && !quest.claimed),
        ...quests.where((quest) => quest.claimed),
      ];

  Widget _card(Quest quest) => QuestCard(
        key: ValueKey('quest-${quest.id}'),
        quest: quest,
        busy: _busy,
        onClaim: () => _claim(quest),
        onOpen: () => _open(quest),
      );

  List<Widget> _period(
      QuestBoard board, QuestBoardKind kind, String title, String time) {
    final chest = board.chestOf(kind);
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 17, color: AppColors.mutedInk),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      time,
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      if (chest != null)
        _ChestCard(chest: chest, busy: _busy, onClaim: () => _claim(chest)),
      for (final quest in _sorted(board.on(kind)))
        if (!quest.isChest) _card(quest),
    ];
  }

  List<Widget> _journey(QuestBoard board) {
    final chapters = <int, List<Quest>>{};
    for (final quest in board.on(QuestBoardKind.journey)) {
      chapters.putIfAbsent(quest.chapter, () => []).add(quest);
    }
    final loadout = ref.watch(petLoadoutProvider);
    return [
      for (final MapEntry(key: chapter, value: quests) in chapters.entries)
        JourneyChapter(
          chapter: chapter,
          quests: quests,
          current: chapter == board.currentChapter,
          loadout: loadout,
          busy: _busy,
          onClaim: _claim,
          onOpen: _open,
        ),
    ];
  }

  static String _timeLeft(DateTime end) {
    final left = end.difference(DateTime.now());
    if (left.inDays >= 1) {
      return tr('Còn {0} ngày {1} giờ', [left.inDays, left.inHours % 24]);
    }
    if (left.inMinutes < 1) return tr('Sắp đổi mới');
    return tr('Còn {0} giờ {1} phút', [left.inHours, left.inMinutes % 60]);
  }
}

/// Says why the coins below are fewer, before anybody has to wonder.
class _TaperNote extends StatelessWidget {
  const _TaperNote({required this.rate});

  final int rate;

  @override
  Widget build(BuildContext context) => Padding(
        key: const Key('quest-taper-note'),
        padding: const EdgeInsets.only(bottom: 14),
        child: InkCard(
          color: AppColors.paleGold,
          child: Row(
            children: [
              const Icon(Icons.savings_rounded, color: AppColors.ink, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(
                    'Tuần này bạn đã nhận rất nhiều xu thưởng thêm, nên nhiệm vụ còn {0}% xu tới thứ Hai. Xu từ bài học và quà trong rương vẫn đủ.',
                    [rate],
                  ),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _ChestCard extends StatelessWidget {
  const _ChestCard({
    required this.chest,
    required this.busy,
    required this.onClaim,
  });

  final Quest chest;
  final bool busy;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkCard(
          color: chest.ready ? AppColors.yellow : AppColors.paleGold,
          child: Row(
            children: [
              QuestChest(ready: chest.ready, opened: chest.claimed),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(chest.title),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    // What is inside is always shown: no surprise boxes.
                    Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CoinAmount(amount: chest.coins, size: 14),
                        if (chest.reward case final item?)
                          Text(
                            '+ ${tr(item.name)}',
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (chest.ready)
                      StickerButton(
                        key: Key('quest-claim-${chest.id}'),
                        label: tr('Mở rương'),
                        minHeight: 46,
                        fontSize: 15,
                        expand: true,
                        surfaceColor: AppColors.duoGreen,
                        borderColor: AppColors.ink,
                        onPressed: busy ? null : onClaim,
                      )
                    else if (chest.claimed)
                      Text(
                        tr('Đã mở. Hẹn bạn lần sau!'),
                        style: const TextStyle(
                          color: Color(0xFF2F7A00),
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    else
                      QuestProgressBar(
                        value: chest.progress,
                        goal: chest.goal,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
