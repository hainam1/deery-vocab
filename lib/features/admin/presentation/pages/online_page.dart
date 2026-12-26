import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/tr.dart';
import '../../data/admin_data.dart';
import '../admin_labels.dart';
import '../widgets/admin_ui.dart';
import 'users_page.dart' show PersonLine, personName;

/// Who has the app open right now, and how long the others are gone. Asks again
/// by itself; the server measures the times.
class OnlinePage extends ConsumerStatefulWidget {
  const OnlinePage({super.key, required this.openUser});

  static const refreshEvery = Duration(seconds: 10);

  final ValueChanged<String> openUser;

  @override
  ConsumerState<OnlinePage> createState() => _OnlinePageState();
}

class _OnlinePageState extends ConsumerState<OnlinePage> {
  String _filter = 'all';
  int _page = 0;
  late final Timer _timer;

  AdminQuery get _query =>
      AdminQuery('admin_online', {'p_filter': _filter, 'p_page': _page});

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(OnlinePage.refreshEvery, (_) {
      if (!ref.read(adminDataProvider(_query)).isLoading) {
        ref.invalidate(adminDataProvider(_query));
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: _query,
        // Every ten seconds the page would blink.
        dimWhileLoading: false,
        builder: (context, data) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminGrid.tiles(
              children: [
                StatTile(
                  label: tr('Đang dùng'),
                  value: groupedNumber(data['using'].number),
                  note: tr('App đang mở và có thao tác'),
                ),
                StatTile(
                  label: tr('Mở nhưng không thao tác'),
                  value: groupedNumber(data['idle'].number),
                  note: tr('Từ 5 phút trở lên'),
                ),
                StatTile(
                  label: tr('Rời trong 1 giờ qua'),
                  value: groupedNumber(data['left_hour'].number),
                ),
                StatTile(
                  label: tr('Có vào app hôm nay'),
                  value: groupedNumber(data['today'].number),
                ),
              ],
            ),
            const SizedBox(height: AdminGrid.gap),
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminChoice(
                    values: {
                      'all': tr('Tất cả'),
                      'here': tr('Đang mở app'),
                      'hour': tr('Rời trong 1 giờ qua'),
                    },
                    selected: _filter,
                    onChanged: (value) => setState(() {
                      _filter = value;
                      _page = 0;
                    }),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('Tự cập nhật mỗi 10 giây. Mất mạng thì sau khoảng 1 phút mới tính là đã rời.'),
                    style: AdminText.muted,
                  ),
                  const SizedBox(height: 14),
                  _list(data),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _list(AdminJson data) {
    final rows = data['rows'].list;
    if (rows.isEmpty) {
      return AdminMessage(
        _filter == 'here'
            ? tr('Lúc này không có ai đang mở app.')
            : tr('Chưa có ai trong danh sách này.'),
        icon: Icons.person_off_rounded,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminTable(
          minWidth: 700,
          columns: [
            AdminColumn(tr('Người dùng'), flex: 4),
            AdminColumn(tr('Trạng thái'), flex: 5),
            AdminColumn(tr('Thiết bị'), flex: 2),
          ],
          rows: [
            for (final person in rows)
              [
                PersonLine(
                  avatarUrl: person['avatar_url'].text,
                  name: personName(person),
                  detail: person['email'].text,
                ),
                _state(person),
                Text([
                  for (final platform in person['platforms'].list)
                    platformLabel(platform.text),
                ].join(', ')),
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

  /// On two lines, so that a phone does not cut the time off.
  Widget _state(AdminJson person) {
    final time = spanText(person['seconds'].count);
    final (label, since) = switch (person['state'].text) {
      'using' => (
          StateLabel.good(tr('Đang dùng')),
          tr('Vào {0} trước', [time])
        ),
      'idle' => (
          StateLabel.warning(tr('Không thao tác')),
          tr('Đã {0}', [time])
        ),
      'left' => (
          StateLabel.quiet(tr('Đã rời')),
          tr('{0} trước', [time]),
        ),
      // An older version of the app does not say when it was left.
      _ => (
          StateLabel.quiet(tr('Chưa rõ lúc rời')),
          tr('Mở app {0} trước', [time])
        ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [label, Text(since)],
    );
  }
}
