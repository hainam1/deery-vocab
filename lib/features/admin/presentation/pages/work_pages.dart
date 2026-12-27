import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../data/admin_data.dart';
import '../admin_actions.dart';
import '../admin_labels.dart';
import '../widgets/admin_ui.dart';
import 'users_page.dart';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, required this.openUser});

  final ValueChanged<String> openUser;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  String _filter = 'open';
  int _page = 0;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminChoice(
            values: {
              'open': tr('Chưa xử lý'),
              'done': tr('Đã xử lý'),
              'all': tr('Tất cả'),
            },
            selected: _filter,
            onChanged: (value) => setState(() {
              _filter = value;
              _page = 0;
            }),
          ),
          const SizedBox(height: 14),
          AdminLoader(
            query: AdminQuery(
              'admin_feedback',
              {'p_filter': _filter, 'p_page': _page},
            ),
            builder: (context, data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data['rows'].list.isEmpty)
                  AdminCard(
                    child: AdminMessage(
                      tr('Không có góp ý nào ở đây.'),
                      icon: Icons.mark_email_read_rounded,
                    ),
                  ),
                for (final line in data['rows'].list) ...[
                  _FeedbackCard(line: line, openUser: widget.openUser),
                  const SizedBox(height: 12),
                ],
                AdminPager(
                  page: _page,
                  total: data['total'].count,
                  onChanged: (page) => setState(() => _page = page),
                ),
              ],
            ),
          ),
        ],
      );
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.line, required this.openUser});

  final AdminJson line;
  final ValueChanged<String> openUser;

  @override
  Widget build(BuildContext context) {
    final isDone = line['handled_at'].time != null;
    final isBug = line['kind'].text == 'bug';
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isBug ? Icons.bug_report_rounded : Icons.lightbulb_rounded,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isBug ? tr('Báo lỗi') : tr('Ý tưởng'),
                  style: AdminText.title,
                ),
              ),
              Text(agoText(line['created_at'].time), style: AdminText.muted),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(line['message'].text, style: AdminText.body),
          const SizedBox(height: 10),
          Text(
            [
              platformLabel(line['platform'].text),
              tr('bản {0}', [line['app_version'].text]),
              if (line['email'].text.isNotEmpty) line['email'].text,
            ].join(' · '),
            style: AdminText.muted,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              AdminButton(
                label: isDone ? tr('Mở lại') : tr('Đã xử lý xong'),
                icon: isDone ? Icons.undo_rounded : Icons.check_rounded,
                primary: !isDone,
                onPressed: () => runAdminAction(
                  context,
                  'admin_handle_feedback',
                  {'p_id': line['id'].text, 'p_done': !isDone},
                  done: isDone
                      ? tr('Đã mở lại góp ý.')
                      : tr('Đã đánh dấu xử lý xong.'),
                ),
              ),
              AdminButton(
                label: tr('Xem {0}', [personName(line)]),
                icon: Icons.person_rounded,
                onPressed: () => openUser(line['user_id'].text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key, required this.openUser});

  final ValueChanged<String> openUser;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: const AdminQuery('admin_reports'),
        builder: (context, data) => data.list.isEmpty
            ? AdminCard(
                child: AdminMessage(
                  tr('Chưa có nội dung nào bị báo cáo.'),
                  icon: Icons.verified_user_rounded,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in data.list) ...[
                    AdminCard(child: _ReportLine(line, openUser)),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
      );
}

class _ReportLine extends ConsumerWidget {
  const _ReportLine(this.line, this.openUser);

  final AdminJson line;
  final ValueChanged<String> openUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = line['hidden'].isTrue;
    final path = line['object_path'].text;
    final photo = path.isEmpty ? null : ref.watch(adminHuntPhotoProvider(path));
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      children: [
        if (photo != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 132,
              height: 132,
              child: ColoredBox(
                color: AdminColors.line,
                child: photo.hasValue
                    ? Image.memory(
                        photo.requireValue,
                        fit: BoxFit.cover,
                        cacheWidth: 264,
                        semanticLabel: tr('Ảnh bị báo cáo'),
                      )
                    : Icon(
                        photo.hasError
                            ? Icons.broken_image_rounded
                            : Icons.image_rounded,
                        color: AdminColors.muted,
                      ),
              ),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                switch (line['kind'].text) {
                  'hunt' => tr('Ảnh săn từ: {0}', [line['title'].text]),
                  'chat' => tr('Tin nhắn: {0}', [line['title'].text]),
                  'user' => tr('Tài khoản: {0}', [line['title'].text]),
                  _ => tr('Lớp: {0}', [line['title'].text]),
                },
                style: AdminText.title,
              ),
              if (line['detail'].text.isNotEmpty)
                Text(line['detail'].text, style: AdminText.body),
              const SizedBox(height: 4),
              Text(
                [
                  tr('{0} lượt báo cáo', [line['reports'].count]),
                  if (line['owner'].text.isNotEmpty) line['owner'].text,
                  agoText(line['created_at'].time),
                ].join(' · '),
                style: AdminText.muted,
              ),
              const SizedBox(height: 6),
              if (line['kind'].text == 'user')
                hidden
                    ? StateLabel.quiet(tr('Đang bị cấm chat'))
                    : StateLabel.warning(tr('Đang được chat'))
              else
                hidden
                    ? StateLabel.quiet(tr('Đang ẩn với mọi người'))
                    : StateLabel.warning(tr('Đang hiện với mọi người')),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (!hidden)
                    AdminButton(
                      label: line['kind'].text == 'user'
                          ? tr('Cấm chat 7 ngày')
                          : tr('Ẩn nội dung'),
                      icon: Icons.visibility_off_rounded,
                      primary: true,
                      onPressed: () => _hide(context, true),
                    ),
                  AdminButton(
                    label: hidden
                        ? tr('Hiện lại và xóa báo cáo')
                        : tr('Giữ lại và xóa báo cáo'),
                    icon: Icons.verified_rounded,
                    onPressed: () => _hide(context, false),
                  ),
                  if (line['kind'].text == 'chat')
                    AdminButton(
                      label: tr('Cấm chat 7 ngày'),
                      icon: Icons.block_rounded,
                      onPressed: () => runAdminAction(
                        context,
                        'admin_hide_content',
                        {
                          'p_kind': 'chat_ban',
                          'p_id': line['owner_id'].text,
                          'p_hidden': true,
                        },
                        done: tr('Đã cấm chat 7 ngày.'),
                      ),
                    ),
                  if (line['owner_id'].text.isNotEmpty)
                    AdminButton(
                      label: tr('Xem người đăng'),
                      icon: Icons.person_rounded,
                      onPressed: () => openUser(line['owner_id'].text),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _hide(BuildContext context, bool hide) => runAdminAction(
        context,
        'admin_hide_content',
        {
          'p_kind': line['kind'].text,
          'p_id': line['id'].text,
          'p_hidden': hide,
        },
        done: hide ? tr('Đã ẩn nội dung.') : tr('Đã xóa các báo cáo.'),
      );
}

class GiftCodesPage extends StatefulWidget {
  const GiftCodesPage({super.key});

  @override
  State<GiftCodesPage> createState() => _GiftCodesPageState();
}

class _GiftCodesPageState extends State<GiftCodesPage> {
  String _search = '';
  int _page = 0;

  Future<void> _create() async {
    final codes = await showDialog<List<String>>(
      context: context,
      builder: (_) => const NewGiftCodesDialog(),
    );
    if (codes == null || !mounted) return;
    setState(() {
      _search = '';
      _page = 0;
    });
    await showDialog<void>(
      context: context,
      builder: (_) => _NewCodesReady(codes: codes),
    );
  }

  @override
  Widget build(BuildContext context) => AdminCard(
        title: tr('Mã quà'),
        note: tr('Người dùng nhập mã trong Cài đặt, mỗi người một lần mỗi mã'),
        trailing: AdminButton(
          key: const Key('admin-new-codes'),
          label: tr('Tạo mã'),
          icon: Icons.add_rounded,
          primary: true,
          onPressed: _create,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              onSubmitted: (text) => setState(() {
                _search = text.trim();
                _page = 0;
              }),
              maxLength: 60,
              textInputAction: TextInputAction.search,
              style: AdminText.body,
              decoration: adminInput(
                label: tr('Tìm mã hoặc ghi chú rồi nhấn Enter'),
                icon: Icons.search_rounded,
              ).copyWith(counterText: ''),
            ),
            const SizedBox(height: 14),
            AdminLoader(
              query: AdminQuery(
                'admin_gift_codes',
                {'p_search': _search, 'p_page': _page},
              ),
              builder: (context, data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (data['rows'].list.isEmpty)
                    AdminMessage(
                      tr('Chưa có mã nào. Nhấn Tạo mã để bắt đầu.'),
                      icon: Icons.card_giftcard_rounded,
                    )
                  else
                    AdminTable(
                      minWidth: 760,
                      columns: [
                        AdminColumn(tr('Mã'), flex: 3),
                        AdminColumn(tr('Quà'), flex: 2),
                        AdminColumn(tr('Đã dùng'), flex: 2, isNumber: true),
                        AdminColumn(tr('Hết hạn'), flex: 2, isNumber: true),
                        AdminColumn(tr('Tình trạng'), flex: 2),
                        const AdminColumn('', flex: 2, isNumber: true),
                      ],
                      rows: [
                        for (final code in data['rows'].list)
                          _row(context, code),
                      ],
                    ),
                  AdminPager(
                    page: _page,
                    total: data['total'].count,
                    onChanged: (page) => setState(() => _page = page),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  List<Widget> _row(BuildContext context, AdminJson code) {
    final limit = code['max_uses'].maybeNumber;
    final expires = code['expires_at'].time;
    final isActive = code['is_active'].isTrue;
    final amount = groupedNumber(code['reward_amount'].number);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(code['code'].text, style: AdminText.figure),
          if (code['note'].text.isNotEmpty)
            Text(code['note'].text, style: AdminText.muted),
        ],
      ),
      Text(
        code['reward_kind'].text == 'coins'
            ? tr('{0} xu vàng', [amount])
            : tr('{0} ngày Deery Pro', [amount]),
      ),
      Text(
        '${groupedNumber(code['used_count'].number)} / '
        '${limit == null ? '∞' : groupedNumber(limit)}',
      ),
      Text(expires == null ? tr('Không hết hạn') : dayText(expires)),
      if (!isActive)
        StateLabel.quiet(tr('Đã dừng'))
      else if (expires != null && expires.isBefore(DateTime.now()))
        StateLabel.quiet(tr('Hết hạn'))
      else if (limit != null && code['used_count'].number >= limit)
        StateLabel.quiet(tr('Hết lượt'))
      else
        StateLabel.good(tr('Đang phát')),
      TextButton(
        onPressed: () => runAdminAction(
          context,
          'admin_set_gift_code',
          {'p_id': code['id'].text, 'p_active': !isActive},
          done: isActive ? tr('Đã dừng mã.') : tr('Mã dùng được trở lại.'),
        ),
        child: Text(isActive ? tr('Dừng mã') : tr('Mở lại')),
      ),
    ];
  }
}

class NewGiftCodesDialog extends ConsumerStatefulWidget {
  const NewGiftCodesDialog({super.key});

  @override
  ConsumerState<NewGiftCodesDialog> createState() => _NewGiftCodesDialogState();
}

class _NewGiftCodesDialogState extends ConsumerState<NewGiftCodesDialog> {
  final _name = TextEditingController();
  final _count = TextEditingController(text: '10');
  final _amount = TextEditingController();
  final _limit = TextEditingController(text: '1');
  final _note = TextEditingController();
  bool _random = false;
  String _kind = 'coins';
  DateTime? _expires;
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    for (final field in [_name, _count, _amount, _limit, _note]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final amount = int.tryParse(_amount.text) ?? 0;
    final limit = _limit.text.isEmpty ? null : int.tryParse(_limit.text);
    final problem = !_random && _name.text.trim().isEmpty
        ? tr('Hãy đặt tên cho mã.')
        : amount < 1
            ? tr('Hãy nhập phần quà lớn hơn 0.')
            : limit == 0
                ? tr('Số người dùng phải lớn hơn 0, hoặc để trống.')
                : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      final answer = await ref.read(adminCallProvider)(
        'admin_create_gift_codes',
        {
          'p_code': _random ? '' : _name.text,
          'p_count': _random ? int.tryParse(_count.text) ?? 0 : 1,
          'p_kind': _kind,
          'p_amount': amount,
          'p_max_uses': limit,
          'p_expires_at': _expires?.toUtc().toIso8601String(),
          'p_note': _note.text,
        },
      );
      ref.invalidate(adminDataProvider);
      if (!mounted) return;
      Navigator.of(context)
          .pop([for (final code in AdminJson(answer).list) code.text]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _expires ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (day == null || !mounted) return;
    // The chosen day still counts in full.
    setState(() => _expires = DateTime(day.year, day.month, day.day, 23, 59));
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    Widget number(TextEditingController field, String label, {String? hint}) =>
        TextField(
          controller: field,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: AdminText.body,
          decoration: adminInput(label: label, hint: hint),
        );
    return AdminDialog(
      title: tr('Tạo mã quà'),
      isBusy: _isSending,
      actions: [
        AdminButton(
          key: const Key('admin-create-codes'),
          label: _isSending ? tr('Đang tạo...') : tr('Tạo mã'),
          primary: true,
          onPressed: _isSending ? null : _create,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminChoice(
            values: {
              false: tr('Một mã tự đặt tên'),
              true: tr('Nhiều mã ngẫu nhiên'),
            },
            selected: _random,
            onChanged: (value) => setState(() => _random = value),
          ),
          gap,
          if (_random)
            number(_count, tr('Số mã cần tạo (tối đa 200)'))
          else
            TextField(
              key: const Key('admin-code-name'),
              controller: _name,
              maxLength: 24,
              textCapitalization: TextCapitalization.characters,
              style: AdminText.body,
              decoration: adminInput(label: tr('Tên mã'), hint: 'TET2027')
                  .copyWith(counterText: ''),
            ),
          gap,
          RewardFields(
            kind: _kind,
            amount: _amount,
            onKind: (kind) => setState(() => _kind = kind),
          ),
          gap,
          number(
            _limit,
            tr('Số người dùng được mỗi mã'),
            hint: tr('Để trống: không giới hạn'),
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: Text(
                  _expires == null
                      ? tr('Không hết hạn')
                      : tr('Dùng tới hết ngày {0}', [dayText(_expires!)]),
                  style: AdminText.body,
                ),
              ),
              if (_expires != null)
                IconButton(
                  tooltip: tr('Bỏ ngày hết hạn'),
                  onPressed: () => setState(() => _expires = null),
                  icon: const Icon(Icons.close_rounded),
                ),
              AdminButton(
                label: tr('Chọn ngày'),
                icon: Icons.event_rounded,
                onPressed: _pickDay,
              ),
            ],
          ),
          gap,
          TextField(
            controller: _note,
            maxLength: 200,
            style: AdminText.body,
            decoration: adminInput(
              label: tr('Ghi chú (chỉ quản trị viên thấy)'),
            ),
          ),
          if (_error != null) StateLabel.critical(_error!),
        ],
      ),
    );
  }
}

class _NewCodesReady extends StatelessWidget {
  const _NewCodesReady({required this.codes});

  final List<String> codes;

  @override
  Widget build(BuildContext context) => AdminDialog(
        title: tr('Đã tạo {0} mã', [codes.length]),
        actions: [
          AdminButton(
            label: tr('Sao chép tất cả'),
            icon: Icons.copy_rounded,
            primary: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: codes.join('\n')));
              if (!context.mounted) return;
              showTopNotification(
                context,
                SnackBar(content: Text(tr('Đã sao chép.'))),
              );
            },
          ),
        ],
        child: SelectableText(codes.join('\n'), style: AdminText.figure),
      );
}
