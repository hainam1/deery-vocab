import 'package:flutter/material.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../data/admin_data.dart';
import '../admin_actions.dart';
import '../admin_labels.dart';
import '../widgets/admin_charts.dart';
import '../widgets/admin_ui.dart';

const _gap = SizedBox(height: AdminGrid.gap);

class AppHealthPage extends StatelessWidget {
  const AppHealthPage({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: AdminQuery('admin_app_health', {'p_days': days}),
        builder: (context, data) {
          final dates = data['days'].list;
          final errors = data['errors'].list;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminCard(
                title: tr('Nền tảng và tốc độ mở app'),
                note: tr('Từ lúc bắt đầu tới khi thấy màn hình đầu tiên'),
                child: data['platforms'].list.isEmpty
                    ? AdminMessage(tr('Chưa có dữ liệu trong kỳ này.'))
                    : AdminTable(
                        columns: [
                          AdminColumn(tr('Nền tảng'), flex: 2),
                          AdminColumn(tr('Người dùng'), isNumber: true),
                          AdminColumn(tr('Lần mở'), isNumber: true),
                          AdminColumn(
                            tr('Mở app thường gặp'),
                            flex: 2,
                            isNumber: true,
                          ),
                          AdminColumn(
                            tr('5% chậm nhất'),
                            flex: 2,
                            isNumber: true,
                          ),
                        ],
                        rows: [
                          for (final line in data['platforms'].list)
                            [
                              Text(platformLabel(line['name'].text)),
                              Text(groupedNumber(line['people'].number)),
                              Text(groupedNumber(line['opens'].number)),
                              Text(durationText(line['p50_ms'].maybeNumber)),
                              Text(durationText(line['p95_ms'].maybeNumber)),
                            ],
                        ],
                      ),
              ),
              _gap,
              AdminGrid(
                children: [
                  DayChart(
                    title: tr('Lỗi ứng dụng mỗi ngày'),
                    note: tr('Số lần lỗi được máy người dùng tự gửi về'),
                    days: [
                      for (final day in dates)
                        DateTime.tryParse(day['day'].text) ?? DateTime(2000),
                    ],
                    form: DayChartForm.columns,
                    series: [
                      DaySeries(
                        tr('Lỗi'),
                        AdminColors.red,
                        [for (final day in dates) day['errors'].number],
                      ),
                    ],
                  ),
                  AdminCard(
                    title: tr('Phiên bản đang dùng'),
                    note: tr('Số người dùng mỗi bản'),
                    child: RankBars(
                      rows: [
                        for (final line in data['versions'].list)
                          RankRow(line['name'].text, line['n'].number),
                      ],
                    ),
                  ),
                ],
              ),
              _gap,
              AdminCard(
                title: tr('Danh sách lỗi'),
                note: tr(
                  'Cùng một lỗi được gộp lại. Lỗi đã sửa sẽ hiện lại nếu còn xảy ra.',
                ),
                child: errors.isEmpty
                    ? AdminMessage(
                        tr('Không có lỗi nào trong kỳ này.'),
                        icon: Icons.check_circle_outline_rounded,
                      )
                    : Column(
                        children: [
                          for (final error in errors)
                            _ErrorLine(
                              error,
                              key: ValueKey(error['fingerprint'].text),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      );
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.error, {super.key});

  final AdminJson error;

  @override
  Widget build(BuildContext context) {
    final isFixed = error['fixed_at'].time != null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AdminColors.line)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            title: Text(
              error['message'].text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdminText.body,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  isFixed
                      ? StateLabel.good(tr('Đã sửa'))
                      : StateLabel.critical(tr('Còn mở')),
                  Text(
                    [
                      tr('{0} lần', [groupedNumber(error['times'].number)]),
                      platformLabel(error['platform'].text),
                      tr('bản {0}', [error['app_version'].text]),
                      agoText(error['last_seen'].time),
                    ].join(' · '),
                    style: AdminText.muted,
                  ),
                ],
              ),
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AdminColors.canvas,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  error['stack'].text.isEmpty
                      ? tr('Không có vị trí lỗi.')
                      : error['stack'].text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: AdminButton(
                  label: isFixed ? tr('Mở lại') : tr('Đánh dấu đã sửa'),
                  icon: isFixed ? Icons.undo_rounded : Icons.check_rounded,
                  onPressed: () => runAdminAction(
                    context,
                    'admin_fix_error',
                    {
                      'p_fingerprint': error['fingerprint'].text,
                      'p_fixed': !isFixed,
                    },
                    done: isFixed
                        ? tr('Đã mở lại lỗi.')
                        : tr('Đã đánh dấu lỗi được sửa.'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SystemPage extends StatelessWidget {
  const SystemPage({super.key});

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: const AdminQuery('admin_system'),
        builder: (context, data) {
          final buckets = data['buckets'].list;
          final files =
              buckets.fold<num>(0, (sum, b) => sum + b['bytes'].number);
          final migrations = data['migrations'];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminGrid.tiles(
                children: [
                  StatTile(
                    label: tr('Dung lượng dữ liệu'),
                    value: bytesText(data['database_bytes'].number),
                  ),
                  StatTile(
                    label: tr('Dung lượng ảnh'),
                    value: bytesText(files),
                    note: tr('{0} tệp', [
                      groupedNumber(
                        buckets.fold<num>(
                            0, (sum, b) => sum + b['files'].number),
                      ),
                    ]),
                  ),
                  StatTile(
                    label: tr('Kết nối đang mở'),
                    value: '${data['connections'].count}',
                    note: tr('Tối đa {0}', [data['max_connections'].count]),
                  ),
                  StatTile(
                    label: tr('Đọc từ bộ nhớ nhanh'),
                    value: data['cache_hit'].maybeNumber == null
                        ? '–'
                        : '${groupedNumber(data['cache_hit'].number, decimals: 1)}%',
                    note: tr('Nên trên 95%'),
                  ),
                  if (migrations.raw != null)
                    StatTile(
                      label: tr('Bản cập nhật dữ liệu'),
                      value: '${migrations['count'].count}',
                      note: tr('Mới nhất {0}', [migrations['latest'].text]),
                    ),
                ],
              ),
              if (data['calls'].list.isNotEmpty) ...[
                _gap,
                AdminCard(
                  title: tr('Yêu cầu tốn thời gian nhất'),
                  note: tr('Tính từ lần đặt lại thống kê gần nhất'),
                  child: AdminTable(
                    minWidth: 460,
                    columns: [
                      AdminColumn(tr('Yêu cầu'), flex: 3),
                      AdminColumn(tr('Số lần'), isNumber: true),
                      AdminColumn(tr('Trung bình'), isNumber: true),
                      AdminColumn(tr('Chậm nhất'), isNumber: true),
                    ],
                    rows: [
                      for (final line in data['calls'].list)
                        [
                          Text(line['name'].text),
                          Text(groupedNumber(line['calls'].number)),
                          Text(durationText(line['mean_ms'].maybeNumber)),
                          Text(durationText(line['max_ms'].maybeNumber)),
                        ],
                    ],
                  ),
                ),
              ],
              _gap,
              AdminGrid(
                children: [
                  AdminCard(
                    title: tr('Bảng dữ liệu lớn nhất'),
                    child: RankBars(
                      rows: [
                        for (final line in data['tables'].list)
                          RankRow(
                            line['name'].text,
                            line['bytes'].number,
                            label: bytesText(line['bytes'].number),
                            note: tr('{0} dòng', [
                              groupedNumber(line['rows'].number),
                            ]),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AdminCard(
                        title: tr('Kho ảnh'),
                        child: RankBars(
                          rows: [
                            for (final line in buckets)
                              RankRow(
                                line['name'].text,
                                line['bytes'].number,
                                label: bytesText(line['bytes'].number),
                                note: tr('{0} tệp', [
                                  groupedNumber(line['files'].number),
                                ]),
                              ),
                          ],
                        ),
                      ),
                      if (data['jobs'].list.isNotEmpty) ...[
                        _gap,
                        AdminCard(
                          title: tr('Việc chạy tự động'),
                          child: AdminTable(
                            minWidth: 420,
                            columns: [
                              AdminColumn(tr('Tên'), flex: 3),
                              AdminColumn(tr('Kết quả'), flex: 2),
                              AdminColumn(
                                tr('Lần cuối'),
                                flex: 2,
                                isNumber: true,
                              ),
                            ],
                            rows: [
                              for (final job in data['jobs'].list)
                                [
                                  Text(job['name'].text),
                                  _jobState(job),
                                  Text(agoText(job['last_run'].time)),
                                ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      );

  Widget _jobState(AdminJson job) => switch (job['last_status'].text) {
        _ when !job['active'].isTrue => StateLabel.quiet(tr('Đã tắt')),
        'succeeded' => StateLabel.good(tr('Tốt')),
        'failed' => StateLabel.critical(tr('Lỗi')),
        '' => StateLabel.quiet(tr('Chưa chạy')),
        _ => StateLabel.warning(tr('Đang chạy')),
      };
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => AdminCard(
        title: tr('Nhật ký quản trị'),
        note: tr('Mọi thay đổi làm từ trang này, không xóa được'),
        child: AdminLoader(
          query: AdminQuery('admin_history', {'p_page': _page}),
          builder: (context, data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data['rows'].list.isEmpty)
                AdminMessage(tr('Chưa có thay đổi nào.'))
              else
                AdminTable(
                  columns: [
                    AdminColumn(tr('Việc đã làm'), flex: 3),
                    AdminColumn(tr('Với'), flex: 3),
                    AdminColumn(tr('Chi tiết'), flex: 4),
                    AdminColumn(tr('Người làm'), flex: 2),
                    AdminColumn(tr('Lúc'), flex: 2, isNumber: true),
                  ],
                  rows: [
                    for (final line in data['rows'].list)
                      [
                        Text(actionLabel(line['action'].text)),
                        Text(
                          historyTarget(line),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(historyDetail(line), style: AdminText.muted),
                        Text(line['admin'].text),
                        Text(
                          line['at'].time == null
                              ? ''
                              : dayTimeText(line['at'].time!),
                        ),
                      ],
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
}

String historyTarget(AdminJson line) {
  final target = line['target'].text;
  if (line['action'].text != 'content') return target;
  return line['detail']['kind'].text == 'class'
      ? tr('Lớp: {0}', [target])
      : tr('Ảnh săn từ: {0}', [target]);
}

String historyDetail(AdminJson line) {
  final detail = line['detail'];
  final amount = groupedNumber(detail['amount'].number);
  final gift = detail['kind'].text == 'pro_days'
      ? tr('{0} ngày Deery Pro', [amount])
      : tr('{0} xu vàng', [amount]);
  final note = detail['note'].text;
  return switch (line['action'].text) {
    'reward' || 'gift_code_new' => note.isEmpty ? gift : '$gift · $note',
    'gift_code_state' => detail['active'].isTrue ? tr('Mở lại') : tr('Dừng mã'),
    'content' => detail['hidden'].isTrue ? tr('Đã ẩn') : tr('Cho hiện'),
    'feedback' => detail['done'].isTrue ? tr('Đã xử lý') : tr('Mở lại'),
    'app_error' => detail['fixed'].isTrue ? tr('Đã sửa') : tr('Mở lại'),
    _ => '',
  };
}
