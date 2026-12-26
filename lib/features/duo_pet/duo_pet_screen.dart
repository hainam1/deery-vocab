import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/server_error_message.dart';
import '../../shared/share/share_picture.dart';
import '../../shared/widgets/app_user_avatar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/gold_coin_icon.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/popup_page.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/top_notification.dart';
import '../pet_shop/domain/shop_models.dart' show ShopRarity;
import '../pet_shop/presentation/widgets/shop_item_tile.dart' show rarityColor;
import '../solo_arena/domain/arena_models.dart' show ArenaFriend;
import '../solo_arena/presentation/screens/solo_lobby_screen.dart'
    show arenaFriendsProvider;
import 'duo_hatch_dialog.dart';
import 'duo_pet_art.dart';
import 'duo_pet_card.dart';
import 'duo_pet_models.dart';
import 'duo_pet_provider.dart';

const _titleStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 18,
  fontWeight: FontWeight.w900,
);
const _bodyStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 15,
  fontWeight: FontWeight.w700,
);

/// The pet two friends raise together.
class DuoPetScreen extends ConsumerStatefulWidget {
  const DuoPetScreen({super.key});

  @override
  ConsumerState<DuoPetScreen> createState() => _DuoPetScreenState();
}

class _DuoPetScreenState extends ConsumerState<DuoPetScreen> {
  final _picture = GlobalKey();
  final _name = TextEditingController();
  String? _friendId;
  bool _busy = false;
  bool _showCard = false;
  bool _revealing = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    String message;
    try {
      await action();
      message = done ?? '';
    } catch (error) {
      message = serverErrorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message.isNotEmpty) {
      showTopNotification(context, SnackBar(content: Text(message)));
    }
  }

  DuoPetController get _controller => ref.read(duoPetProvider.notifier);

  /// Shows the hatching once to each friend, whoever hit last.
  Future<void> _reveal(DuoPet? duo) async {
    if (duo?.petId == null || _revealing) return;
    _revealing = true;
    final storage = await SharedPreferences.getInstance();
    final key = 'duo_hatch_seen_${duo!.id}';
    if (storage.getBool(key) != true && mounted) {
      await storage.setBool(key, true);
      if (mounted) await showDuoHatch(context, duo);
    }
    _revealing = false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(duoPetProvider, (_, next) => _reveal(next.valueOrNull?.duo));
    final state = ref.watch(duoPetProvider);
    return PopupPage(
      title: tr('Nuôi chung thú cưng'),
      onRefresh: () async => ref.refresh(duoPetProvider.future),
      children: state.when(
        skipLoadingOnRefresh: true,
        loading: () => const [
          Padding(
            padding: EdgeInsets.all(60),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
        error: (error, _) => [
          InkMessage(
            icon: Icons.cloud_off_rounded,
            title: serverErrorMessage(error),
            action: StickerButton(
              label: tr('Thử lại'),
              surfaceColor: AppColors.yellow,
              minHeight: 48,
              fontSize: 15,
              onPressed: () => ref.invalidate(duoPetProvider),
            ),
          ),
        ],
        data: (value) => switch (value.duo) {
          final duo? => _active(duo),
          null => _start(value.invites),
        },
      ),
    );
  }

  // With a pet.

  List<Widget> _active(DuoPet duo) {
    final next = duo.stage.next;
    final bothToday = duo.me.studiedToday && duo.partner.studiedToday;
    return [
      InkCard(
        key: const Key('duo-stage'),
        radius: 24,
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 250,
              child: DuoPetArt(
                petId: duo.petId,
                days: duo.days,
                sulking: duo.sulking,
                happy: bothToday,
                semanticLabel: duo.name,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          duo.name,
                          style: _titleStyle.copyWith(fontSize: 24),
                        ),
                      ),
                      InkTag(
                        label: tr(duo.stage.label),
                        color: AppColors.mint,
                      ),
                    ],
                  ),
                  if (duo.rarity case final rarity?) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(tr(duo.species!), style: _bodyStyle),
                        ),
                        InkTag(
                          key: const Key('duo-rarity'),
                          label: tr(rarity.label),
                          color: rarityColor(rarity),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  _GrowthBar(days: duo.days, stage: duo.stage),
                  const SizedBox(height: 8),
                  Text(
                    next == null
                        ? tr('{0} ngày cùng học. Bé đã trưởng thành!',
                            [duo.days])
                        : duo.eggReady
                            ? tr('Trứng rung rinh rồi, cả hai cùng đập nhé!')
                            : next == DuoStage.baby
                                ? tr('Cùng học thêm {0} ngày nữa là trứng nở.',
                                    [next.days - duo.days])
                                : tr('Cùng học thêm {0} ngày nữa để thành {1}.',
                                    [next.days - duo.days, tr(next.label)]),
                    key: const Key('duo-next'),
                    style: _bodyStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (duo.gold case final gold?) _goldCard(gold) else _eggCard(duo),
      const SizedBox(height: 14),
      InkCard(
        color: duo.sulking ? const Color(0xFFFFE1DA) : AppColors.softWhite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              bothToday
                  ? tr('Hôm nay bé no rồi. Mai gặp lại!')
                  : duo.sulking
                      ? tr(
                          '{0} đang dỗi. Hai bạn cùng học hôm nay là bé vui lại.',
                          [duo.name])
                      : tr('Bé chỉ lớn khi cả hai cùng học trong ngày.'),
              key: const Key('duo-message'),
              style: _titleStyle.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _member(duo.me, isMe: true)),
                const SizedBox(width: 10),
                Expanded(child: _member(duo.partner)),
              ],
            ),
            if (!bothToday) ...[
              const SizedBox(height: 14),
              if (!duo.me.studiedToday)
                StickerButton(
                  key: const Key('duo-study'),
                  label: tr('Vào học một bài'),
                  surfaceColor: AppColors.duoGreen,
                  minHeight: 50,
                  fontSize: 16,
                  expand: true,
                  onPressed: () => context.go('/home'),
                )
              else
                StickerButton(
                  key: const Key('duo-nudge'),
                  label: tr('Gọi {0} vào học', [duo.partner.name]),
                  icon: const Icon(Icons.campaign_rounded, size: 22),
                  surfaceColor: AppColors.yellow,
                  minHeight: 50,
                  fontSize: 16,
                  expand: true,
                  onPressed: _busy
                      ? null
                      : () =>
                          _run(_controller.nudge, done: tr('Đã nhắn bạn ấy.')),
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Quà mỗi lần bé lớn'), style: _titleStyle),
            for (final reward in duo.rewards) _reward(duo, reward),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (_showCard) ...[
        Center(
          child: SizedBox(
            width: 290,
            child: InkCard(
              radius: 22,
              padding: EdgeInsets.zero,
              clip: true,
              elevation: 5,
              child: SharePicture(
                boundary: _picture,
                child: DuoPetCard(duo: duo),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ShareButtons(
          boundary: _picture,
          fileName: 'deery-nuoi-chung.png',
          text: tr('Tụi tớ đang nuôi chung {0} trên Deery Vocab!', [duo.name]),
        ),
      ] else
        StickerButton(
          key: const Key('duo-show-card'),
          label: tr('Khoe bé'),
          icon: const Icon(Icons.auto_awesome_rounded, size: 20),
          surfaceColor: AppColors.mint,
          minHeight: 50,
          fontSize: 15,
          expand: true,
          onPressed: () => setState(() => _showCard = true),
        ),
      const SizedBox(height: 18),
      Center(
        child: TextButton(
          key: const Key('duo-end'),
          onPressed: _busy ? null : () => _end(duo),
          child: Text(
            tr('Ngừng nuôi chung'),
            style: _bodyStyle.copyWith(
              color: AppColors.mutedInk,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _eggCard(DuoPet duo) => InkCard(
        color: duo.eggReady ? AppColors.yellow : AppColors.softWhite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Ai đang ở trong trứng?'), style: _titleStyle),
            const SizedBox(height: 8),
            _odds(duo.odds),
            const SizedBox(height: 10),
            if (!duo.eggReady)
              Text(
                tr('Đủ {0} ngày cùng học thì hai bạn cùng đập trứng.',
                    [DuoStage.baby.days]),
                style: _bodyStyle,
              )
            else ...[
              if (duo.hitByMe || duo.hitByPartner) ...[
                Text(
                  duo.hitByMe
                      ? tr(
                          'Bạn đã đập. Chờ {0} đập nữa là nở! Quá một ngày thì bạn tự đập tiếp được.',
                          [duo.partner.name])
                      : tr('{0} đã đập rồi, còn bạn thôi!', [duo.partner.name]),
                  key: const Key('duo-hit-message'),
                  style: _bodyStyle,
                ),
                const SizedBox(height: 10),
              ],
              StickerButton(
                key: const Key('duo-hit'),
                label: duo.hitByMe ? tr('Đập tiếp') : tr('Đập trứng'),
                icon: const Icon(Icons.gavel_rounded, size: 22),
                surfaceColor:
                    duo.hitByMe ? AppColors.softWhite : AppColors.coral,
                minHeight: 54,
                fontSize: 17,
                expand: true,
                onPressed: _busy ? null : () => _run(_controller.hit),
              ),
            ],
          ],
        ),
      );

  Widget _odds(Map<ShopRarity, int> odds) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: rarity, value: percent) in odds.entries)
            InkTag(
              label: '${tr(rarity.label)} $percent%',
              color: rarityColor(rarity),
            ),
        ],
      );

  Widget _goldCard(DuoGold gold) => InkCard(
        key: const Key('duo-gold'),
        color: AppColors.paleGold,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const GoldCoinIcon(size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    switch (gold.laidToday) {
                      true => tr('Hôm nay bé đẻ vàng!'),
                      false => tr('Hôm nay bé chưa đẻ vàng. Mai thử lại nhé!'),
                      null => tr('Hôm nay cùng học, bé có {0}% đẻ vàng.',
                          [gold.chance]),
                    },
                    style: _titleStyle.copyWith(fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr('Mỗi lần đẻ, mỗi bạn được {0} xu. Bé càng hiếm và càng lớn thì càng hay đẻ.',
                  [gold.coins]),
              style: _bodyStyle.copyWith(fontSize: 14),
            ),
            if (gold.waiting > 0) ...[
              const SizedBox(height: 12),
              StickerButton(
                key: const Key('duo-collect'),
                label: tr('Nhặt {0} xu vàng', [gold.waiting * gold.coins]),
                surfaceColor: AppColors.yellow,
                minHeight: 50,
                fontSize: 16,
                expand: true,
                onPressed: _busy
                    ? null
                    : () => _run(
                          _controller.collectGold,
                          done: tr('Bạn nhận {0} xu vàng.',
                              [gold.waiting * gold.coins]),
                        ),
              ),
            ],
          ],
        ),
      );

  Future<void> _end(DuoPet duo) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Ngừng nuôi {0}?', [duo.name]),
      message: tr(
          'Bé sẽ rời đi với cả hai bạn và không quay lại được. Xu đã nhận vẫn giữ nguyên.'),
      confirmLabel: tr('Ngừng nuôi'),
      destructive: true,
    );
    if (confirmed && mounted) await _run(_controller.end);
  }

  Widget _member(DuoMember member, {bool isMe = false}) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: member.studiedToday
              ? const Color(0xFFDDF7C8)
              : AppColors.paleGold,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink, width: 1.8),
        ),
        child: Row(
          children: [
            AppUserAvatar(avatarUrl: member.avatarUrl, size: 38),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMe ? tr('Bạn') : member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _titleStyle.copyWith(fontSize: 14),
                  ),
                  Text(
                    member.studiedToday ? tr('Đã học') : tr('Chưa học'),
                    style: _bodyStyle.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(
              member.studiedToday
                  ? Icons.check_circle_rounded
                  : Icons.schedule_rounded,
              size: 20,
              color: member.studiedToday
                  ? const Color(0xFF2E7D00)
                  : AppColors.mutedInk,
            ),
          ],
        ),
      );

  Widget _reward(DuoPet duo, DuoReward reward) {
    final ready = duo.days >= reward.days && !reward.claimed;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tr('{0}: {1} ngày', [
                tr(DuoStage.at(reward.days).label),
                reward.days,
              ]),
              style: _bodyStyle,
            ),
          ),
          if (reward.claimed)
            const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D00))
          else if (ready)
            StickerButton(
              key: Key('duo-claim-${reward.days}'),
              label: tr('Nhận {0}', [reward.coins]),
              icon: const GoldCoinIcon(size: 20),
              surfaceColor: AppColors.yellow,
              minHeight: 44,
              fontSize: 14,
              onPressed: _busy
                  ? null
                  : () => _run(
                        () => _controller.claim(reward.days),
                        done: tr('Bạn nhận {0} xu vàng.', [reward.coins]),
                      ),
            )
          else
            CoinAmount(amount: reward.coins, size: 15),
        ],
      ),
    );
  }

  // Without a pet.

  List<Widget> _start(List<DuoPet> invites) {
    final incoming = invites.where((invite) => !invite.invitedByMe);
    final outgoing = invites.where((invite) => invite.invitedByMe).firstOrNull;
    return [
      for (final invite in incoming) ...[
        _incoming(invite),
        const SizedBox(height: 14),
      ],
      if (outgoing != null) _outgoing(outgoing) else _create(),
    ];
  }

  Widget _incoming(DuoPet invite) => InkCard(
        key: Key('duo-invite-${invite.id}'),
        color: AppColors.paleGold,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: DuoPetArt(petId: invite.petId, days: 0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('{0} rủ bạn cùng nuôi “{1}”.',
                        [invite.partner.name, invite.name]),
                    style: _titleStyle.copyWith(fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StickerButton(
                    key: Key('duo-accept-${invite.id}'),
                    label: tr('Nuôi luôn'),
                    surfaceColor: AppColors.duoGreen,
                    minHeight: 48,
                    fontSize: 15,
                    expand: true,
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => _controller.respond(invite.id, accept: true)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StickerButton(
                    key: Key('duo-decline-${invite.id}'),
                    label: tr('Từ chối'),
                    minHeight: 48,
                    fontSize: 15,
                    expand: true,
                    onPressed: _busy
                        ? null
                        : () => _run(() =>
                            _controller.respond(invite.id, accept: false)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _outgoing(DuoPet invite) => InkCard(
        key: const Key('duo-waiting'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DuoPetArt(petId: invite.petId, days: 0),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr('Đang chờ {0} nhận lời nuôi “{1}”.',
                  [invite.partner.name, invite.name]),
              textAlign: TextAlign.center,
              style: _titleStyle,
            ),
            const SizedBox(height: 14),
            StickerButton(
              key: const Key('duo-cancel'),
              label: tr('Rút lời mời'),
              minHeight: 48,
              fontSize: 15,
              expand: true,
              onPressed: _busy
                  ? null
                  : () =>
                      _run(() => _controller.respond(invite.id, accept: false)),
            ),
          ],
        ),
      );

  Widget _create() {
    final friends = ref.watch(arenaFriendsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkCard(
          color: AppColors.paleGold,
          child: Text(
            tr('Rủ một người bạn thân ấp chung quả trứng. Cùng học đủ 3 ngày thì hai bạn cùng đập, bên trong là bé nào chỉ trứng mới biết. Một người bỏ thì bé dỗi cả hai.'),
            style: _bodyStyle,
          ),
        ),
        const SizedBox(height: 14),
        if (friends.isEmpty)
          InkCard(
            child: Column(
              children: [
                Text(
                  tr('Bạn cần kết bạn trước đã.'),
                  textAlign: TextAlign.center,
                  style: _titleStyle,
                ),
                const SizedBox(height: 12),
                StickerButton(
                  key: const Key('duo-find-friend'),
                  label: tr('Tìm bạn'),
                  surfaceColor: AppColors.yellow,
                  minHeight: 48,
                  fontSize: 15,
                  expand: true,
                  onPressed: () => context.go('/friends'),
                ),
              ],
            ),
          )
        else
          InkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('1. Chọn bạn thân'), style: _titleStyle),
                const SizedBox(height: 8),
                for (final friend in friends) _friend(friend),
                const SizedBox(height: 16),
                Text(tr('2. Đặt tên cho bé'), style: _titleStyle),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('duo-name'),
                  controller: _name,
                  maxLength: 16,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[\p{L}\p{N} ]', unicode: true),
                    ),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: tr('Ví dụ: Bơ, Mochi, Trà Sữa'),
                  ),
                ),
                const SizedBox(height: 12),
                StickerButton(
                  key: const Key('duo-invite'),
                  label: tr('Gửi lời mời'),
                  surfaceColor: AppColors.duoGreen,
                  minHeight: 52,
                  fontSize: 16,
                  expand: true,
                  onPressed: _busy ||
                          _friendId == null ||
                          _name.text.trim().isEmpty
                      ? null
                      : () => _run(() =>
                          _controller.invite(_friendId!, _name.text.trim())),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _friend(ArenaFriend friend) {
    final selected = friend.id == _friendId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: Key('duo-friend-${friend.id}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _friendId = friend.id),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: selected ? AppColors.yellow : AppColors.softWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.ink, width: 1.8),
            ),
            child: Row(
              children: [
                AppUserAvatar(avatarUrl: friend.avatarUrl, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    friend.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _bodyStyle.copyWith(fontWeight: FontWeight.w900),
                  ),
                ),
                if (selected) const Icon(Icons.check_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GrowthBar extends StatelessWidget {
  const _GrowthBar({required this.days, required this.stage});

  final int days;
  final DuoStage stage;

  @override
  Widget build(BuildContext context) {
    final next = stage.next;
    final value = next == null
        ? 1.0
        : ((days - stage.days) / (next.days - stage.days)).clamp(0.0, 1.0);
    return Container(
      height: 20,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(999),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 2.2),
      ),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: value,
        heightFactor: 1,
        child: const ColoredBox(color: AppColors.duoGreen),
      ),
    );
  }
}
