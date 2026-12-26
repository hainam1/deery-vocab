import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../core/utils/random_uuid.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../data/admin_data.dart';
import '../admin_labels.dart';
import '../widgets/admin_charts.dart' show shortDay;
import '../widgets/admin_ui.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key, required this.openUser});

  final ValueChanged<String> openUser;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  Timer? _typing;
  String _search = '';
  String _filter = 'all';
  String _sort = 'newest';
  int _page = 0;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _type(String text) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      setState(() {
        _search = text.trim();
        _page = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) => AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('admin-user-search'),
              onChanged: _type,
              maxLength: 100,
              style: AdminText.body,
              decoration: adminInput(
                label: tr('Tìm theo tên, tên đăng nhập hoặc email'),
                icon: Icons.search_rounded,
              ).copyWith(counterText: ''),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              children: [
                AdminChoice(
                  values: {
                    'all': tr('Tất cả'),
                    'new': tr('Mới 7 ngày'),
                    'active': tr('Hoạt động 7 ngày'),
                    'quiet': tr('Vắng 30 ngày'),
                    'pro': 'Pro',
                  },
                  selected: _filter,
                  onChanged: (value) => setState(() {
                    _filter = value;
                    _page = 0;
                  }),
                ),
                AdminChoice(
                  values: {
                    'newest': tr('Mới nhất'),
                    'seen': tr('Hoạt động gần nhất'),
                    'coins': tr('Nhiều xu'),
                    'scans': tr('Quét nhiều'),
                  },
                  selected: _sort,
                  onChanged: (value) => setState(() {
                    _sort = value;
                    _page = 0;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AdminLoader(
              query: AdminQuery('admin_users', {
                'p_search': _search,
                'p_filter': _filter,
                'p_sort': _sort,
                'p_page': _page,
              }),
              builder: _list,
            ),
          ],
        ),
      );

  Widget _list(BuildContext context, AdminJson data) {
    final rows = data['rows'].list;
    if (rows.isEmpty) {
      return AdminMessage(
        tr('Không có người dùng nào khớp.'),
        icon: Icons.person_search_rounded,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminTable(
          minWidth: 760,
          columns: [
            AdminColumn(tr('Người dùng'), flex: 5),
            AdminColumn(tr('Gói'), flex: 2),
            AdminColumn(tr('Xu'), flex: 2, isNumber: true),
            AdminColumn(tr('Lượt quét'), flex: 2, isNumber: true),
            AdminColumn(tr('Chuỗi'), isNumber: true),
            AdminColumn(tr('Đăng ký'), flex: 2, isNumber: true),
            AdminColumn(tr('Vào app'), flex: 3, isNumber: true),
          ],
          rows: [
            for (final person in rows)
              [
                PersonLine(
                  avatarUrl: person['avatar_url'].text,
                  name: personName(person),
                  detail: person['email'].text,
                ),
                person['pro_until'].time == null
                    ? Text(tr('Miễn phí'))
                    : StateLabel.good(
                        tr('Pro tới {0}', [
                          shortDay(person['pro_until'].time!.toLocal()),
                        ]),
                      ),
                Text(groupedNumber(person['coins'].number)),
                Text(groupedNumber(person['scans'].number)),
                Text(groupedNumber(person['streak'].number)),
                Text(
                  person['created_at'].time == null
                      ? ''
                      : dayText(person['created_at'].time!),
                ),
                person['here'].isTrue
                    ? StateLabel.good(tr('Đang mở app'))
                    : Text(agoText(person['last_seen'].time)),
              ],
          ],
          onTap: (index) => widget.openUser(rows[index]['id'].text),
        ),
        AdminPager(
          page: _page,
          total: data['total'].count,
          onChanged: (page) => setState(() => _page = page),
        ),
      ],
    );
  }
}

String personName(AdminJson person) => [
      person['display_name'].text,
      person['username'].text,
      person['name'].text,
      person['email'].text,
    ].firstWhere((name) => name.isNotEmpty, orElse: () => '?');

class PersonLine extends StatelessWidget {
  const PersonLine({
    super.key,
    required this.avatarUrl,
    required this.name,
    required this.detail,
    this.size = 34,
  });

  final String avatarUrl;
  final String name;
  final String detail;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          AppUserAvatar(avatarUrl: avatarUrl, size: size, borderWidth: 1),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdminText.muted,
                  ),
              ],
            ),
          ),
        ],
      );
}

/// Everything about one person that support needs, and the gift button.
class UserDetailDialog extends StatelessWidget {
  const UserDetailDialog({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context) => AdminDialog(
        title: tr('Chi tiết người dùng'),
        width: 760,
        child: AdminLoader(
          query: AdminQuery('admin_user', {'p_user_id': userId}),
          builder: _content,
        ),
      );

  Widget _content(BuildContext context, AdminJson data) {
    String day(String key) =>
        data[key].time == null ? '–' : dayTimeText(data[key].time!);
    final lines = data['coin_lines'].list;
    final facts = <(String, String)>[
      (tr('Tên đăng nhập'), data['username'].text),
      (
        'Email',
        data['email_confirmed'].isTrue
            ? data['email'].text
            : tr('{0} (chưa xác nhận)', [data['email'].text]),
      ),
      (
        tr('Đăng nhập bằng'),
        data['sign_in_with']
            .list
            .map((way) => signInLabel(way.text))
            .join(', '),
      ),
      (tr('Đăng ký'), day('created_at')),
      (tr('Đăng nhập gần nhất'), day('last_sign_in')),
      (
        tr('Đang học'),
        data['learning'].text.isEmpty
            ? '–'
            : learningLanguageLabel(data['learning'].text),
      ),
      (
        tr('Thiết bị'),
        data['devices'].list.isEmpty
            ? '–'
            : [
                for (final device in data['devices'].list)
                  '${platformLabel(device['platform'].text)} ${device['app_version'].text}',
              ].join(', '),
      ),
      (tr('Mã người dùng'), data['id'].text),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DefaultTextStyle.merge(
                style: AdminText.title,
                child: PersonLine(
                  avatarUrl: data['avatar_url'].text,
                  name: personName(data),
                  detail: data['pro_until'].time == null
                      ? tr('Gói miễn phí')
                      : tr('Pro tới {0}', [dayText(data['pro_until'].time!)]),
                  size: 52,
                ),
              ),
            ),
            const SizedBox(width: 12),
            AdminButton(
              key: const Key('admin-give-reward'),
              label: tr('Tặng quà'),
              icon: Icons.card_giftcard_rounded,
              primary: true,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => RewardDialog(
                  userId: userId,
                  name: personName(data),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AdminGrid.tiles(
          children: [
            StatTile(
              label: tr('Xu'),
              value: groupedNumber(data['coins'].number),
            ),
            StatTile(
              label: tr('Chuỗi ngày'),
              value: groupedNumber(data['streak'].number),
            ),
            StatTile(
              label: tr('Lượt quét'),
              value: groupedNumber(data['scans'].number),
              note: tr('Hôm nay {0}', [data['scans_today'].count]),
            ),
            StatTile(
              label: tr('Bài học xong'),
              value: groupedNumber(data['lessons'].number),
            ),
            StatTile(
              label: tr('Ảnh đã lưu'),
              value: groupedNumber(data['photos'].number),
              note: tr('{0} trận đấu', [data['arena'].count]),
            ),
            StatTile(
              label: tr('Bạn bè'),
              value: groupedNumber(data['friends'].number),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final (label, value) in facts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(label, style: AdminText.muted),
                ),
                Expanded(child: SelectableText(value, style: AdminText.body)),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Text(tr('20 lần đổi xu gần nhất'), style: AdminText.title),
        const SizedBox(height: 8),
        if (lines.isEmpty)
          AdminMessage(tr('Chưa có lịch sử xu.'))
        else
          AdminTable(
            minWidth: 420,
            columns: [
              AdminColumn(tr('Lý do'), flex: 3),
              AdminColumn(tr('Thay đổi'), flex: 2, isNumber: true),
              AdminColumn(tr('Số dư'), flex: 2, isNumber: true),
              AdminColumn(tr('Lúc'), flex: 3, isNumber: true),
            ],
            rows: [
              for (final line in lines)
                [
                  Text(coinKindLabel(line['kind'].text)),
                  Text(
                    '${line['amount'].number > 0 ? '+' : ''}${groupedNumber(line['amount'].number)}',
                  ),
                  Text(groupedNumber(line['balance'].number)),
                  Text(
                    line['at'].time == null
                        ? ''
                        : dayTimeText(line['at'].time!),
                  ),
                ],
            ],
          ),
      ],
    );
  }
}

/// A plain, wide dialog that fits a phone.
class AdminDialog extends StatelessWidget {
  const AdminDialog({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.width = 480,
    this.isBusy = false,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final double width;

  /// Stays open while something is being sent, so its answer is seen.
  final bool isBusy;

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !isBusy,
      child: Dialog(
        backgroundColor: AdminColors.canvas,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AdminText.title.copyWith(fontSize: 18),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Đóng'),
                      onPressed:
                          isBusy ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: child,
                ),
              ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 10,
                    overflowSpacing: 8,
                    overflowAlignment: OverflowBarAlignment.end,
                    children: actions,
                  ),
                ),
            ],
          ),
        ),
      ));
}

class RewardDialog extends ConsumerStatefulWidget {
  const RewardDialog({super.key, required this.userId, required this.name});

  final String userId;
  final String name;

  @override
  ConsumerState<RewardDialog> createState() => _RewardDialogState();
}

class _RewardDialogState extends ConsumerState<RewardDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  /// One id for this gift: sending again after a lost answer pays once.
  final _operationId = createRandomUuidV4();
  String _kind = 'coins';
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final amount = int.tryParse(_amount.text);
    if (amount == null || amount < 1) {
      setState(() => _error = tr('Hãy nhập một số lớn hơn 0.'));
      return;
    }
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      await ref.read(adminCallProvider)('admin_give_reward', {
        'p_operation_id': _operationId,
        'p_user_id': widget.userId,
        'p_kind': _kind,
        'p_amount': amount,
        'p_note': _note.text,
      });
      ref.invalidate(adminDataProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AdminDialog(
        title: tr('Tặng quà cho {0}', [widget.name]),
        isBusy: _isSending,
        actions: [
          AdminButton(
            key: const Key('admin-reward-send'),
            label: _isSending ? tr('Đang gửi...') : tr('Gửi quà'),
            primary: true,
            onPressed: _isSending ? null : _send,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RewardFields(
              kind: _kind,
              amount: _amount,
              error: _error,
              onKind: (kind) => setState(() => _kind = kind),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLength: 200,
              style: AdminText.body,
              decoration: adminInput(
                label: tr('Lý do (chỉ quản trị viên thấy)'),
              ),
            ),
            Text(
              tr('Người nhận mở Thông báo rồi bấm Nhận quà. Quà giữ trong 90 ngày.'),
              style: AdminText.muted,
            ),
          ],
        ),
      );
}

/// What to give and how much, shared by gifts and gift codes.
class RewardFields extends StatelessWidget {
  const RewardFields({
    super.key,
    required this.kind,
    required this.amount,
    required this.onKind,
    this.error,
  });

  final String kind;
  final TextEditingController amount;
  final ValueChanged<String> onKind;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminChoice(
            values: {
              'coins': tr('Xu vàng'),
              'pro_days': tr('Ngày Deery Pro'),
            },
            selected: kind,
            onChanged: onKind,
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('admin-reward-amount'),
            controller: amount,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: AdminText.body,
            decoration: adminInput(
              label: kind == 'coins' ? tr('Số xu') : tr('Số ngày'),
            ).copyWith(errorText: error),
          ),
        ],
      );
}
