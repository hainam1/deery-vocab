import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/server_error_message.dart';
import '../../shared/navigation/popup_box.dart';
import '../../shared/share/share_links.dart';
import '../../shared/share/share_picture.dart';
import '../../shared/widgets/app_user_avatar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/popup_page.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/top_notification.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import 'class_battle.dart';
import 'class_battle_card.dart';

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

/// Study classes race for a week, Monday to Sunday.
class ClassBattleScreen extends ConsumerStatefulWidget {
  const ClassBattleScreen({super.key, this.code});

  /// From an invitation link.
  final String? code;

  @override
  ConsumerState<ClassBattleScreen> createState() => _ClassBattleScreenState();
}

class _ClassBattleScreenState extends ConsumerState<ClassBattleScreen> {
  final _picture = GlobalKey();
  late final _code = TextEditingController(text: widget.code);
  final _name = TextEditingController();
  final _school = TextEditingController();
  bool _busy = false;
  bool _showCard = false;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _school.dispose();
    super.dispose();
  }

  ClassBattleController get _controller =>
      ref.read(classBattleProvider.notifier);

  Future<T?> _run<T>(Future<T> Function() action, {String? done}) async {
    if (_busy) return null;
    setState(() => _busy = true);
    String message;
    T? result;
    try {
      result = await action();
      message = done ?? '';
    } catch (error) {
      message = serverErrorMessage(error);
    }
    if (!mounted) return result;
    setState(() => _busy = false);
    if (message.isNotEmpty) {
      showTopNotification(context, SnackBar(content: Text(message)));
    }
    return result;
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    final team = await _run(() => _controller.preview(code));
    if (team == null || !mounted) return;
    final confirmed = await confirmDialog(
      context,
      title: tr('Vào lớp {0}?', [team.name]),
      message: [
        [
          if (team.school.isNotEmpty) team.school,
          tr('{0} thành viên', [team.members]),
        ].join(', '),
        tr('Chủ lớp duyệt là bạn vào. Các bạn trong lớp sẽ thấy tên, ảnh đại diện và số từ bạn học mỗi tuần.'),
      ].join('. '),
      confirmLabel: tr('Gửi yêu cầu'),
    );
    if (confirmed && mounted) {
      await _run(() => _controller.join(code),
          done: tr('Đã gửi yêu cầu tham gia.'));
    }
  }

  Future<void> _enter(RaceableClass item) async {
    if (item.competing) {
      await _run(() => _controller.enter(item));
      return;
    }
    final school = await showDialog<String>(
      context: context,
      builder: (_) => _SchoolDialog(item: item),
    );
    if (school != null && mounted) {
      await _run(() => _controller.enter(item, school: school));
    }
  }

  Future<void> _leave(ClassTeam team) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Thôi thi đấu cho lớp {0}?', [team.name]),
      message: tr(
          'Số từ bạn học tuần này sẽ không còn tính cho lớp. Bạn vẫn ở trong lớp học.'),
      confirmLabel: tr('Thôi thi đấu'),
      destructive: true,
    );
    if (confirmed && mounted) await _run(_controller.leave);
  }

  Future<void> _withdraw(ClassTeam team) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Rút lớp {0} khỏi cuộc đua?', [team.name]),
      message: tr(
          'Lớp biến mất khỏi bảng xếp hạng và điểm tuần này không còn. Lớp học vẫn giữ nguyên.'),
      confirmLabel: tr('Rút lớp'),
      destructive: true,
    );
    if (confirmed && mounted) await _run(() => _controller.withdraw(team));
  }

  Future<void> _report(ClassTeam team) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Báo cáo tên lớp {0}?', [team.name]),
      message: tr(
          'Dùng khi tên lớp hoặc tên trường thô tục, giả mạo. Nhiều người báo cáo thì lớp bị ẩn khỏi bảng.'),
      confirmLabel: tr('Báo cáo'),
      destructive: true,
    );
    if (confirmed && mounted) {
      await _run(() => _controller.report(team),
          done: tr('Cảm ơn bạn đã báo cáo.'));
    }
  }

  @override
  Widget build(BuildContext context) => PopupPage(
        title: tr('Đại chiến lớp'),
        onRefresh: () async => ref.refresh(classBattleProvider.future),
        children: ref.watch(classBattleProvider).when(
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
                    onPressed: () => ref.invalidate(classBattleProvider),
                  ),
                ),
              ],
              data: (battle) => [
                if (battle.mine case final team?)
                  ..._mine(team, battle)
                else
                  ..._start(battle),
                const SizedBox(height: 16),
                _board(battle),
                if (battle.mine case final team?) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      _link('class-leave', tr('Thôi thi đấu'),
                          () => _leave(team)),
                      if (team.isOwner && team.groupId != null)
                        _link('class-withdraw', tr('Rút cả lớp'),
                            () => _withdraw(team)),
                    ],
                  ),
                ],
              ],
            ),
      );

  Widget _link(String key, String label, VoidCallback onPressed) => TextButton(
        key: Key(key),
        onPressed: _busy ? null : onPressed,
        child: Text(
          label,
          style: _bodyStyle.copyWith(
            color: AppColors.mutedInk,
            decoration: TextDecoration.underline,
          ),
        ),
      );

  /// Study classes the player could race for.
  Widget _classes(String title, List<RaceableClass> classes) => InkCard(
        key: const Key('class-choices'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: _titleStyle),
            for (final item in classes) ...[
              const SizedBox(height: 12),
              Text(item.name, style: _bodyStyle.copyWith(fontSize: 16)),
              const SizedBox(height: 6),
              if (item.competing || item.isOwner)
                StickerButton(
                  key: Key('class-enter-${item.groupId}'),
                  label: item.competing
                      ? tr('Thi đấu cho lớp này')
                      : tr('Cho lớp thi đấu'),
                  surfaceColor: AppColors.yellow,
                  minHeight: 50,
                  fontSize: 16,
                  expand: true,
                  onPressed: _busy ? null : () => _enter(item),
                )
              else
                Text(
                  tr('Chủ lớp chưa cho lớp thi đấu.'),
                  style: _bodyStyle.copyWith(
                    fontSize: 14,
                    color: AppColors.mutedInk,
                  ),
                ),
            ],
          ],
        ),
      );

  Widget _waiting(String name) => InkCard(
        key: const Key('class-waiting'),
        color: AppColors.mint,
        child: Text(
          tr('Đang chờ chủ lớp {0} duyệt.', [name]),
          style: _bodyStyle,
        ),
      );

  Widget _joinCard() => InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Vào lớp bằng mã'), style: _titleStyle),
            const SizedBox(height: 10),
            TextField(
              key: const Key('class-code'),
              controller: _code,
              maxLength: 8,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
              ],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('Mã lớp, 8 ký tự')),
            ),
            const SizedBox(height: 10),
            StickerButton(
              key: const Key('class-join'),
              label: tr('Tìm lớp'),
              surfaceColor: AppColors.duoGreen,
              minHeight: 50,
              fontSize: 16,
              expand: true,
              onPressed:
                  !_busy && const {6, 8}.contains(_code.text.trim().length)
                      ? _join
                      : null,
            ),
          ],
        ),
      );

  List<Widget> _start(ClassBattle battle) => [
        InkCard(
          color: AppColors.paleGold,
          child: Text(
            tr('Rủ cả lớp vào học. Mỗi từ học được đều cộng điểm cho lớp, tối đa 30 từ một ngày mỗi bạn. Chủ nhật chốt sổ, lớp vô địch có khung vàng và nền riêng.'),
            style: _bodyStyle,
          ),
        ),
        const SizedBox(height: 14),
        if (battle.waitingFor case final name?) ...[
          _waiting(name),
          const SizedBox(height: 14),
        ],
        if (battle.classes.isNotEmpty) ...[
          _classes(tr('Lớp của bạn'), battle.classes),
          const SizedBox(height: 14),
        ],
        _joinCard(),
        const SizedBox(height: 14),
        InkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Tạo lớp mới'), style: _titleStyle),
              const SizedBox(height: 10),
              TextField(
                key: const Key('class-name'),
                controller: _name,
                maxLength: 24,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr('Tên lớp'),
                  hintText: '10A1',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('class-school'),
                controller: _school,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr('Tên trường'),
                  hintText: 'THPT Lê Lợi',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Tên lớp và tên trường hiện công khai trên bảng xếp hạng. Lớp này cũng dùng để giao bài và chat.'),
                style: _bodyStyle.copyWith(
                  fontSize: 13,
                  color: AppColors.mutedInk,
                ),
              ),
              const SizedBox(height: 10),
              StickerButton(
                key: const Key('class-create'),
                label: tr('Tạo lớp'),
                surfaceColor: AppColors.yellow,
                minHeight: 50,
                fontSize: 16,
                expand: true,
                onPressed: _busy ||
                        _name.text.trim().length < 2 ||
                        _school.text.trim().length < 2
                    ? null
                    : () => _run(() => _controller.create(
                        _name.text.trim(), _school.text.trim())),
              ),
            ],
          ),
        ),
      ];

  List<Widget> _mine(ClassTeam team, ClassBattle battle) {
    final others = [
      for (final item in battle.classes)
        if (item.groupId != team.groupId) item,
    ];
    final missing = classMinimumMembers - team.people.length;
    return [
      // Opened from the link of another class.
      if ((widget.code ?? '').isNotEmpty && widget.code != team.code) ...[
        if (battle.waitingFor case final name?) _waiting(name) else _joinCard(),
        const SizedBox(height: 14),
      ],
      _GoldFrame(
        gold: team.champion,
        child: InkCard(
          key: const Key('class-mine'),
          radius: 22,
          color: team.champion ? AppColors.paleGold : AppColors.softWhite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (team.champion) ...[
                Center(
                  child: InkTag(
                    label: tr('Vô địch tuần trước'),
                    color: classGold,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                team.name,
                textAlign: TextAlign.center,
                style: _titleStyle.copyWith(fontSize: 32, height: 1.1),
              ),
              Text(team.school, textAlign: TextAlign.center, style: _bodyStyle),
              const SizedBox(height: 14),
              Row(
                children: [
                  _number(
                    team.rank == null ? '–' : '#${team.rank}',
                    tr('Hạng'),
                  ),
                  _number('${team.score}', tr('Điểm')),
                  _number('${battle.daysLeft}', tr('Ngày còn lại')),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                missing > 0
                    ? tr(
                        'Cần thêm {0} bạn nữa để lớp được xếp hạng.', [missing])
                    : tr('Điểm là trung bình của cả lớp nên ai học cũng quý.'),
                key: const Key('class-hint'),
                textAlign: TextAlign.center,
                style: _bodyStyle,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      InkCard(
        color: AppColors.mint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              team.code == null
                  ? tr('Lớp chưa có mã mời.')
                  : tr('Mã vào lớp: {0}', [team.code]),
              textAlign: TextAlign.center,
              style: _titleStyle.copyWith(fontSize: 22),
            ),
            if (team.isOwner || team.code != null) const SizedBox(height: 12),
            if (team.isOwner) ...[
              StickerButton(
                key: const Key('class-manage'),
                label: team.code == null
                    ? tr('Mở lớp để tạo mã')
                    : tr('Duyệt và quản lý lớp'),
                icon: const Icon(Icons.school_rounded, size: 22),
                minHeight: 50,
                fontSize: 16,
                expand: true,
                onPressed: () => openFromPopupBox(context, '/groups'),
              ),
              if (team.code != null) const SizedBox(height: 14),
            ],
            if (team.code == null)
              const SizedBox.shrink()
            else if (!_showCard)
              StickerButton(
                key: const Key('class-invite'),
                label: tr('Rủ cả lớp vào'),
                icon: const Icon(Icons.campaign_rounded, size: 22),
                surfaceColor: AppColors.yellow,
                minHeight: 50,
                fontSize: 16,
                expand: true,
                onPressed: () => setState(() => _showCard = true),
              )
            else ...[
              Center(
                child: SizedBox(
                  width: 270,
                  child: InkCard(
                    radius: 22,
                    padding: EdgeInsets.zero,
                    clip: true,
                    elevation: 5,
                    child: SharePicture(
                      boundary: _picture,
                      child: ClassBattleCard(
                        team: team,
                        loadout: ref.watch(petLoadoutProvider),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ShareButtons(
                boundary: _picture,
                fileName: 'deery-dai-chien-lop.png',
                text: tr(
                    'Vào lớp {0} đua điểm trên Deery Vocab với tớ! Mã lớp: {1}',
                    [team.name, team.code]),
                link: publicLink('/class?code=${team.code}'),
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
            Text(
              tr('Thành viên ({0})', [team.people.length]),
              style: _titleStyle,
            ),
            for (final person in team.people) _person(person),
            const SizedBox(height: 12),
            StickerButton(
              key: const Key('class-study'),
              label: tr('Học để ghi điểm'),
              surfaceColor: AppColors.duoGreen,
              minHeight: 50,
              fontSize: 16,
              expand: true,
              onPressed: () => context.go('/home'),
            ),
          ],
        ),
      ),
      if (others.isNotEmpty) ...[
        const SizedBox(height: 14),
        _classes(tr('Lớp khác của bạn'), others),
      ],
    ];
  }

  Widget _number(String value, String label) => Expanded(
        child: Column(
          children: [
            FittedBox(
              child: Text(value, style: _titleStyle.copyWith(fontSize: 30)),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: _bodyStyle.copyWith(
                fontSize: 13,
                color: AppColors.mutedInk,
              ),
            ),
          ],
        ),
      );

  Widget _person(Classmate person) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            AppUserAvatar(avatarUrl: person.avatarUrl, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                person.isMe ? tr('Bạn') : person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _bodyStyle.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            if (person.isOwner)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Tooltip(
                  message: tr('Chủ lớp'),
                  child: const Icon(Icons.star_rounded,
                      color: AppColors.orangeText),
                ),
              ),
            const SizedBox(width: 6),
            Text(tr('{0} từ', [person.words]), style: _bodyStyle),
          ],
        ),
      );

  Widget _board(ClassBattle battle) => InkCard(
        key: const Key('class-board'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (battle.lastWeek.isNotEmpty) ...[
              Text(tr('Bục vinh quang tuần trước'), style: _titleStyle),
              for (final team in battle.lastWeek) _row(team, battle.mine),
              const SizedBox(height: 18),
            ],
            Text(tr('Bảng xếp hạng tuần này'), style: _titleStyle),
            if (battle.board.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  tr('Chưa lớp nào ghi điểm. Lớp bạn mở màn nhé!'),
                  textAlign: TextAlign.center,
                  style: _bodyStyle,
                ),
              )
            else
              for (final team in battle.board) _row(team, battle.mine),
          ],
        ),
      );

  Widget _row(ClassTeam team, ClassTeam? mine) {
    final isMine = team.id == mine?.id;
    final medal = switch (team.rank) {
      1 => classGold,
      2 => const Color(0xFFD5DBE3),
      3 => const Color(0xFFE8A872),
      _ => AppColors.softWhite,
    };
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: isMine ? const Color(0xFFDDF7C8) : AppColors.softWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink, width: isMine ? 2.6 : 1.6),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: medal,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Text(
              '${team.rank}',
              style: _titleStyle.copyWith(fontSize: 14),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _titleStyle.copyWith(fontSize: 16),
                ),
                Text(
                  team.school,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _bodyStyle.copyWith(
                    fontSize: 13,
                    color: AppColors.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${team.score}',
            style: _titleStyle.copyWith(fontSize: 17),
          ),
          if (isMine)
            const SizedBox(width: 10)
          else
            IconButton(
              tooltip: tr('Báo cáo'),
              onPressed: _busy ? null : () => _report(team),
              icon: const Icon(Icons.flag_outlined, size: 18),
            ),
        ],
      ),
    );
  }
}

/// Asks for the name of the school, shown next to the class on the board.
class _SchoolDialog extends StatefulWidget {
  const _SchoolDialog({required this.item});

  final RaceableClass item;

  @override
  State<_SchoolDialog> createState() => _SchoolDialogState();
}

class _SchoolDialogState extends State<_SchoolDialog> {
  late final _school = TextEditingController(text: widget.item.school);

  @override
  void dispose() {
    _school.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Cho lớp {0} thi đấu?', [widget.item.name])),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Tên lớp và tên trường sẽ hiện công khai. Cả lớp thấy số từ mỗi bạn học trong tuần.'),
                style: _bodyStyle,
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('class-enter-school'),
                controller: _school,
                maxLength: 40,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr('Tên trường'),
                  hintText: 'THPT Lê Lợi',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Để sau')),
          ),
          FilledButton(
            key: const Key('class-enter-confirm'),
            onPressed: _school.text.trim().length < 2
                ? null
                : () => Navigator.pop(context, _school.text.trim()),
            child: Text(tr('Cho lớp thi đấu')),
          ),
        ],
      );
}

/// The frame of last week's winner.
class _GoldFrame extends StatelessWidget {
  const _GoldFrame({required this.gold, required this.child});

  final bool gold;
  final Widget child;

  @override
  Widget build(BuildContext context) => gold
      ? Container(
          key: const Key('class-gold-frame'),
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE58A), classGold, Color(0xFFE79A12)],
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.ink, width: 2.5),
          ),
          child: child,
        )
      : child;
}
