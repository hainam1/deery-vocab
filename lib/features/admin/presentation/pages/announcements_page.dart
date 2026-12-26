import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../shared/widgets/ink_select.dart';
import '../../../announcements/announcement_provider.dart';
import '../../data/admin_data.dart';
import '../admin_actions.dart';
import '../widgets/admin_ui.dart';
import 'users_page.dart';

/// Messages to everyone.
class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  int _page = 0;

  Future<void> _create() async {
    final made = await showDialog<bool>(
      context: context,
      builder: (_) => const NewAnnouncementDialog(),
    );
    if (made == true && mounted) setState(() => _page = 0);
  }

  @override
  Widget build(BuildContext context) => AdminCard(
        title: tr('Tin gửi mọi người'),
        note: tr('Hiện trên Trang chủ và trong mục Thông báo của mọi người'),
        trailing: AdminButton(
          key: const Key('admin-new-announcement'),
          label: tr('Viết tin'),
          icon: Icons.add_rounded,
          primary: true,
          onPressed: _create,
        ),
        child: AdminLoader(
          query: AdminQuery('admin_announcements', {'p_page': _page}),
          builder: (context, data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data['rows'].list.isEmpty)
                AdminMessage(
                  tr('Chưa có tin nào. Nhấn Viết tin để bắt đầu.'),
                  icon: Icons.campaign_rounded,
                )
              else
                AdminTable(
                  minWidth: 760,
                  columns: [
                    AdminColumn(tr('Tin'), flex: 4),
                    AdminColumn(tr('Quà'), flex: 3),
                    AdminColumn(tr('Thời gian'), flex: 3),
                    AdminColumn(tr('Tình trạng'), flex: 2),
                    const AdminColumn('', flex: 2, isNumber: true),
                  ],
                  rows: [
                    for (final note in data['rows'].list) _row(context, note),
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
      );

  List<Widget> _row(BuildContext context, AdminJson note) {
    final isActive = note['is_active'].isTrue;
    final starts = note['starts_at'].time;
    final ends = note['ends_at'].time;
    final now = DateTime.now();
    final amount = groupedNumber(note['gift_amount'].number);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(note['title'].text, style: AdminText.figure),
          if (note['body'].text.isNotEmpty)
            Text(note['body'].text, style: AdminText.muted),
        ],
      ),
      if (note['code'].text.isEmpty)
        const Text('—')
      else
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(note['code'].text, style: AdminText.figure),
            Text(
              note['gift_kind'].text == 'coins'
                  ? tr('{0} xu vàng', [amount])
                  : tr('{0} ngày Deery Pro', [amount]),
            ),
            Text(
              tr('{0} người đã nhận', [groupedNumber(note['received'].number)]),
              style: AdminText.muted,
            ),
          ],
        ),
      Text([
        if (starts != null) dayText(starts),
        if (ends != null) dayText(ends),
      ].join(' – ')),
      if (!isActive)
        StateLabel.quiet(tr('Đã dừng'))
      else if (ends != null && !ends.isAfter(now))
        StateLabel.quiet(tr('Đã hết hạn'))
      else if (starts != null && starts.isAfter(now))
        StateLabel.quiet(tr('Chờ tới ngày'))
      else
        StateLabel.good(tr('Đang hiện')),
      TextButton(
        onPressed: () => runAdminAction(
          context,
          'admin_set_announcement',
          {'p_id': note['id'].text, 'p_active': !isActive},
          done: isActive
              ? tr('Đã dừng tin và mã quà đi kèm.')
              : tr('Tin hiện trở lại.'),
        ),
        child: Text(isActive ? tr('Dừng tin') : tr('Mở lại')),
      ),
    ];
  }
}

class NewAnnouncementDialog extends ConsumerStatefulWidget {
  const NewAnnouncementDialog({super.key});

  @override
  ConsumerState<NewAnnouncementDialog> createState() =>
      _NewAnnouncementDialogState();
}

class _NewAnnouncementDialogState extends ConsumerState<NewAnnouncementDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _titleEn = TextEditingController();
  final _bodyEn = TextEditingController();
  final _code = TextEditingController();
  final _amount = TextEditingController();
  bool _hasGift = false;
  String _kind = 'coins';
  String _route = '';
  DateTime _starts = DateUtils.dateOnly(DateTime.now());
  late DateTime _ends = _lastMinute(_starts.add(const Duration(days: 6)));
  bool _isSending = false;
  String? _error;

  /// The chosen last day still counts in full.
  static DateTime _lastMinute(DateTime day) =>
      DateTime(day.year, day.month, day.day, 23, 59);

  @override
  void dispose() {
    for (final field in [_title, _body, _titleEn, _bodyEn, _code, _amount]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDays() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = await showDateRangePicker(
      context: context,
      initialDateRange:
          DateTimeRange(start: _starts, end: DateUtils.dateOnly(_ends)),
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (days == null || !mounted) return;
    setState(() {
      _starts = days.start;
      _ends = _lastMinute(days.end);
    });
  }

  Future<void> _send() async {
    final amount = int.tryParse(_amount.text) ?? 0;
    final problem = _title.text.trim().isEmpty
        ? tr('Hãy viết tiêu đề.')
        : _hasGift && _code.text.trim().isEmpty
            ? tr('Hãy đặt tên cho mã.')
            : _hasGift && amount < 1
                ? tr('Hãy nhập phần quà lớn hơn 0.')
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
      await ref.read(adminCallProvider)('admin_create_announcement', {
        'p_title': _title.text,
        'p_body': _body.text,
        'p_title_en': _titleEn.text,
        'p_body_en': _bodyEn.text,
        'p_route': _route,
        'p_starts_at': _starts.toUtc().toIso8601String(),
        'p_ends_at': _ends.toUtc().toIso8601String(),
        'p_code': _hasGift ? _code.text : null,
        'p_kind': _hasGift ? _kind : null,
        'p_amount': _hasGift ? amount : null,
      });
      ref
        ..invalidate(adminDataProvider)
        ..invalidate(announcementsProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    Widget field(
      String key,
      TextEditingController controller,
      String label,
      int length, {
      int lines = 1,
    }) =>
        TextField(
          key: Key(key),
          controller: controller,
          maxLength: length,
          maxLines: lines,
          style: AdminText.body,
          decoration: adminInput(label: label),
        );
    return AdminDialog(
      title: tr('Viết tin cho mọi người'),
      isBusy: _isSending,
      actions: [
        AdminButton(
          key: const Key('admin-send-announcement'),
          label: _isSending ? tr('Đang gửi...') : tr('Gửi cho mọi người'),
          primary: true,
          onPressed: _isSending ? null : _send,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field('admin-note-title', _title, tr('Tiêu đề'), 80),
          field('admin-note-body', _body, tr('Nội dung'), 300, lines: 3),
          field('admin-note-title-en', _titleEn,
              tr('Tiêu đề tiếng Anh (không bắt buộc)'), 80),
          field('admin-note-body-en', _bodyEn,
              tr('Nội dung tiếng Anh (không bắt buộc)'), 300,
              lines: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Hiện từ {0} đến hết {1}',
                      [dayText(_starts), dayText(_ends)]),
                  style: AdminText.body,
                ),
              ),
              AdminButton(
                label: tr('Chọn ngày'),
                icon: Icons.event_rounded,
                onPressed: _pickDays,
              ),
            ],
          ),
          gap,
          InkSelectField<String>(
            label: tr('Nút mở trang'),
            value: _route,
            options: [
              InkOption(value: '', label: tr('Không có nút')),
              for (final MapEntry(:key, :value) in announcementRoutes().entries)
                InkOption(value: key, label: value),
            ],
            onChanged: (route) => setState(() => _route = route),
          ),
          gap,
          AdminChoice(
            values: {false: tr('Chỉ có tin'), true: tr('Kèm mã quà')},
            selected: _hasGift,
            onChanged: (value) => setState(() => _hasGift = value),
          ),
          if (_hasGift) ...[
            gap,
            TextField(
              key: const Key('admin-note-code'),
              controller: _code,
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
            Text(
              tr('Mọi người đều nhận được, mỗi người một lần, tới khi tin hết hạn.'),
              style: AdminText.muted,
            ),
          ],
          if (_error != null) ...[gap, StateLabel.critical(_error!)],
        ],
      ),
    );
  }
}
