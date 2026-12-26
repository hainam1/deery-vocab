import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../data/admin_data.dart';
import '../admin_labels.dart';
import '../widgets/admin_charts.dart';
import '../widgets/admin_ui.dart';

const _gap = SizedBox(height: AdminGrid.gap);

List<DateTime> _days(AdminJson data) => [
      for (final day in data['days'].list)
        DateTime.tryParse(day['day'].text) ?? DateTime(2000),
    ];

List<num> _values(AdminJson data, String key) =>
    [for (final day in data['days'].list) day[key].number];

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: AdminQuery('admin_overview', {'p_days': days}),
        builder: (context, data) {
          final now = data['now'], before = data['before'], todo = data['todo'];
          final dates = _days(data);
          StatTile moved(String label, String key) => StatTile(
                label: label,
                value: groupedNumber(now[key].number),
                now: now[key].number,
                before: before[key].number,
              );
          StatTile waiting(String label, String key, String page) => StatTile(
                label: label,
                value: groupedNumber(todo[key].number),
                note: todo[key].count == 0 ? tr('Không có việc chờ') : null,
                alert: todo[key].count > 0,
                onTap: () => context.go('/admin/$page'),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminGrid.tiles(
                children: [
                  StatTile(
                    label: tr('Tổng người dùng'),
                    value: groupedNumber(data['users'].number),
                    note: tr('{0} đang dùng Pro', [data['pro'].count]),
                  ),
                  StatTile(
                    label: tr('Hoạt động hôm nay'),
                    value: groupedNumber(data['active_today'].number),
                    note: tr('{0} tổng người dùng', [
                      percentText(
                        data['active_today'].number,
                        data['users'].number,
                      ),
                    ]),
                  ),
                  moved(tr('Người dùng mới'), 'new_users'),
                  moved(tr('Người dùng hoạt động'), 'active'),
                  moved(tr('Lượt quét ảnh'), 'scans'),
                  moved(tr('Bài học xong'), 'lessons'),
                ],
              ),
              _gap,
              AdminGrid.tiles(
                children: [
                  waiting(tr('Góp ý chưa xử lý'), 'feedback', 'feedback'),
                  waiting(tr('Nội dung bị báo cáo'), 'reports', 'reports'),
                  waiting(tr('Lỗi ứng dụng còn mở'), 'errors', 'app'),
                  waiting(tr('Ví xu bị lệch'), 'coin_drift', 'economy'),
                ],
              ),
              _gap,
              AdminGrid(
                children: [
                  DayChart(
                    title: tr('Người dùng hoạt động mỗi ngày'),
                    note: tr('Mở app hoặc có học, quét, nhắn, đấu'),
                    days: dates,
                    series: [
                      DaySeries(
                        tr('Người dùng hoạt động'),
                        AdminColors.blue,
                        _values(data, 'active'),
                      ),
                    ],
                  ),
                  DayChart(
                    title: tr('Người dùng mới mỗi ngày'),
                    note: tr('Tính theo giờ Việt Nam'),
                    days: dates,
                    form: DayChartForm.columns,
                    series: [
                      DaySeries(
                        tr('Người dùng mới'),
                        AdminColors.blue,
                        _values(data, 'new_users'),
                      ),
                    ],
                  ),
                  DayChart(
                    title: tr('Quét ảnh và học bài mỗi ngày'),
                    days: dates,
                    series: [
                      DaySeries(
                        tr('Lượt quét ảnh'),
                        AdminColors.blue,
                        _values(data, 'scans'),
                      ),
                      DaySeries(
                        tr('Bài học xong'),
                        AdminColors.orange,
                        _values(data, 'lessons'),
                      ),
                    ],
                  ),
                  AdminCard(
                    title: tr('Người dùng theo nền tảng'),
                    note: tr('Một người dùng cả web và app được tính ở cả hai'),
                    child: RankBars(
                      rows: [
                        for (final line in data['platforms'].list)
                          RankRow(
                            platformLabel(line['name'].text),
                            line['n'].number,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
}

class ScansPage extends StatelessWidget {
  const ScansPage({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: AdminQuery('admin_scans', {'p_days': days}),
        builder: (context, data) {
          final total = data['total'].number;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminGrid.tiles(
                children: [
                  StatTile(
                    label: tr('Lượt quét ảnh'),
                    value: groupedNumber(total),
                    note: tr('{0} người đã quét', [data['people'].count]),
                  ),
                  StatTile(
                    label: tr('Quét thành công'),
                    value: percentText(data['ok'].number, total),
                    note: tr('{0} lượt lỗi', [data['failed'].count]),
                  ),
                  StatTile(
                    label: tr('Thời gian chờ'),
                    value: durationText(data['p50_ms'].maybeNumber),
                    note: tr('5% chậm nhất: trên {0}', [
                      durationText(data['p95_ms'].maybeNumber),
                    ]),
                  ),
                  StatTile(
                    label: tr('Từ tìm được mỗi ảnh'),
                    value: data['ok'].count == 0
                        ? '–'
                        : groupedNumber(
                            data['words'].number / data['ok'].number,
                            decimals: 1,
                          ),
                  ),
                  StatTile(
                    label: tr('Token đã dùng'),
                    value: groupedNumber(
                      data['input_tokens'].number +
                          data['output_tokens'].number,
                    ),
                    note: tr('{0} vào · {1} ra', [
                      groupedNumber(data['input_tokens'].number),
                      groupedNumber(data['output_tokens'].number),
                    ]),
                  ),
                  StatTile(
                    label: tr('Hết lượt hôm nay'),
                    value: groupedNumber(data['at_limit_today'].number),
                    note: tr('Mỗi người {0} lượt một ngày, Pro {1}', [
                      data['daily_limit'].count,
                      data['daily_limit_pro'].count,
                    ]),
                  ),
                ],
              ),
              _gap,
              DayChart(
                title: tr('Lượt quét mỗi ngày'),
                days: _days(data),
                form: DayChartForm.columns,
                series: [
                  DaySeries(
                    tr('Thành công'),
                    AdminColors.blue,
                    _values(data, 'ok'),
                  ),
                  DaySeries(
                    tr('Lỗi'),
                    AdminColors.red,
                    _values(data, 'failed'),
                  ),
                ],
              ),
              _gap,
              AdminGrid(
                children: [
                  AdminCard(
                    title: tr('Từ được quét nhiều nhất'),
                    note: tr('Số người quét ra từ này'),
                    child: RankBars(
                      rows: [
                        for (final line in data['words_top'].list)
                          RankRow(line['name'].text, line['n'].number),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AdminCard(
                        title: tr('Lý do lỗi'),
                        child: data['errors'].list.isEmpty
                            ? AdminMessage(
                                tr('Không có lượt quét lỗi nào.'),
                                icon: Icons.check_circle_outline_rounded,
                              )
                            : RankBars(
                                color: AdminColors.red,
                                rows: [
                                  for (final line in data['errors'].list)
                                    RankRow(
                                      line['name'].text,
                                      line['n'].number,
                                    ),
                                ],
                              ),
                      ),
                      _gap,
                      AdminCard(
                        title: tr('Mô hình AI đã trả lời'),
                        child: RankBars(
                          rows: [
                            for (final line in data['models'].list)
                              RankRow(
                                line['name'].text,
                                line['n'].number,
                                note: durationText(line['p50_ms'].maybeNumber),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              _gap,
              AdminCard(
                title: tr('Tình trạng mô hình AI'),
                note: tr('Tính từ lúc mô hình được dùng lần đầu'),
                child: AdminTable(
                  columns: [
                    AdminColumn(tr('Mô hình'), flex: 3),
                    AdminColumn(tr('Tình trạng'), flex: 2),
                    AdminColumn(tr('Lỗi hệ thống'), isNumber: true),
                    AdminColumn(tr('Hết hạn mức'), isNumber: true),
                    AdminColumn(tr('Lần cuối tốt'), flex: 2, isNumber: true),
                  ],
                  rows: [
                    for (final line in data['health'].list)
                      [
                        Text(line['model'].text),
                        line['state'].text == 'healthy'
                            ? StateLabel.good(tr('Hoạt động tốt'))
                            : line['state'].text == 'open'
                                ? StateLabel.critical(tr('Đang tạm ngắt'))
                                : StateLabel.warning(tr('Đang thử lại')),
                        Text(groupedNumber(line['failures'].number)),
                        Text(groupedNumber(line['quota_errors'].number)),
                        Text(agoText(line['last_success_at'].time)),
                      ],
                  ],
                ),
              ),
            ],
          );
        },
      );
}

class EconomyPage extends StatelessWidget {
  const EconomyPage({super.key, required this.days, required this.openUser});

  final int days;
  final ValueChanged<String> openUser;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: AdminQuery('admin_economy', {'p_days': days}),
        builder: (context, data) {
          final drift = data['drift'].count;
          final kinds = data['kinds'].list;
          final richest = data['richest'].list;
          List<RankRow> flow(bool incoming) => [
                for (final line in kinds)
                  if (line['total'].number != 0 &&
                      line['total'].number > 0 == incoming)
                    RankRow(
                      coinKindLabel(line['name'].text),
                      line['total'].number,
                      label: groupedNumber(line['total'].number.abs()),
                      note: tr('{0} lần', [groupedNumber(line['n'].number)]),
                    ),
              ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminGrid.tiles(
                children: [
                  StatTile(
                    label: tr('Xu mọi người đang giữ'),
                    value: groupedNumber(data['held'].number),
                    note: tr('Một nửa số ví có tối đa {0} xu', [
                      groupedNumber(data['median'].number),
                    ]),
                  ),
                  StatTile(
                    label: tr('Xu phát ra'),
                    value: groupedNumber(data['earned'].number),
                  ),
                  StatTile(
                    label: tr('Xu tiêu đi'),
                    value: groupedNumber(data['spent'].number),
                    note: tr('{0} số xu phát ra', [
                      percentText(data['spent'].number, data['earned'].number),
                    ]),
                  ),
                  StatTile(
                    label: tr('Ví xu bị lệch'),
                    value: '$drift',
                    note: drift == 0
                        ? tr('Mọi ví khớp với lịch sử')
                        : tr('Số dư khác với lịch sử xu'),
                    alert: drift > 0,
                  ),
                ],
              ),
              _gap,
              DayChart(
                title: tr('Xu phát ra và tiêu đi mỗi ngày'),
                note: tr(
                  'Phát ra nhiều hơn hẳn tiêu đi trong thời gian dài là dấu hiệu lạm phát',
                ),
                days: _days(data),
                series: [
                  DaySeries(
                    tr('Phát ra'),
                    AdminColors.blue,
                    _values(data, 'earned'),
                  ),
                  DaySeries(
                    tr('Tiêu đi'),
                    AdminColors.orange,
                    _values(data, 'spent'),
                  ),
                ],
              ),
              _gap,
              AdminGrid(
                children: [
                  AdminCard(
                    title: tr('Xu đến từ đâu'),
                    child: RankBars(rows: flow(true)),
                  ),
                  AdminCard(
                    title: tr('Xu đi đâu'),
                    child:
                        RankBars(rows: flow(false), color: AdminColors.orange),
                  ),
                  AdminCard(
                    title: tr('Món bán chạy'),
                    child: RankBars(
                      rows: [
                        for (final line in data['items'].list)
                          RankRow(
                            tr(line['name'].text),
                            line['n'].number,
                            note: tr('{0} xu vàng', [
                              groupedNumber(line['coins'].number),
                            ]),
                          ),
                      ],
                    ),
                  ),
                  AdminCard(
                    title: tr('Nhiều xu nhất'),
                    note: tr('Chạm vào một người để xem chi tiết'),
                    child: AdminTable(
                      minWidth: 240,
                      columns: [
                        AdminColumn(tr('Người dùng'), flex: 2),
                        AdminColumn(tr('Xu'), isNumber: true),
                      ],
                      rows: [
                        for (final line in richest)
                          [
                            Text(line['name'].text),
                            Text(groupedNumber(line['coins'].number)),
                          ],
                      ],
                      onTap: (index) => openUser(richest[index]['id'].text),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
}

class LearningPage extends StatelessWidget {
  const LearningPage({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => AdminLoader(
        query: AdminQuery('admin_learning', {'p_days': days}),
        builder: (context, data) {
          final funnel = data['funnel'].list;
          final joined = funnel.isEmpty ? 0 : funnel.first['n'].number;
          List<RankRow> rows(String key, String Function(String) name) => [
                for (final line in data[key].list)
                  if (line['n'].number > 0)
                    RankRow(name(line['name'].text), line['n'].number),
              ]..sort((a, b) => b.value.compareTo(a.value));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminGrid(
                children: [
                  AdminCard(
                    title: tr('Người mới đi được tới đâu'),
                    note: tr('Những người đăng ký trong kỳ này'),
                    child: joined == 0
                        ? AdminMessage(tr('Chưa có ai đăng ký trong kỳ này.'))
                        : RankBars(
                            of: joined,
                            rows: [
                              for (final step in funnel)
                                RankRow(
                                  featureLabel(step['name'].text),
                                  step['n'].number,
                                  note: percentText(step['n'].number, joined),
                                ),
                            ],
                          ),
                  ),
                  AdminCard(
                    title: tr('Tính năng được dùng'),
                    note: tr('Số người dùng mỗi tính năng trong kỳ này'),
                    child: RankBars(rows: rows('features', featureLabel)),
                  ),
                ],
              ),
              _gap,
              AdminCard(
                title: tr('Tỉ lệ quay lại'),
                note: tr(
                  'Người đăng ký mỗi tuần có mở app đúng ngày thứ 1, 7 và 30 sau đó không',
                ),
                child: AdminTable(
                  minWidth: 460,
                  columns: [
                    AdminColumn(tr('Tuần đăng ký'), flex: 2),
                    AdminColumn(tr('Người mới'), isNumber: true),
                    AdminColumn(tr('Sau 1 ngày'), flex: 2),
                    AdminColumn(tr('Sau 7 ngày'), flex: 2),
                    AdminColumn(tr('Sau 30 ngày'), flex: 2),
                  ],
                  rows: [
                    for (final week in data['weeks'].list)
                      [
                        Text(
                          week['week'].time == null
                              ? ''
                              : dayText(week['week'].time!),
                        ),
                        Text(groupedNumber(week['size'].number)),
                        for (final day in [1, 7, 30])
                          ShareCell(
                            part: week['d$day'].count,
                            whole: week['due$day'].count,
                          ),
                      ],
                  ],
                ),
              ),
              _gap,
              AdminGrid(
                children: [
                  AdminCard(
                    title: tr('Ngôn ngữ đang học'),
                    note: tr('Mọi người dùng đã chọn ngôn ngữ'),
                    child: RankBars(
                      rows: rows('languages', learningLanguageLabel),
                    ),
                  ),
                  AdminCard(
                    title: tr('Trò chơi trong đấu trường'),
                    note: tr('Số trận trong kỳ này'),
                    child: RankBars(rows: rows('games', gameLabel)),
                  ),
                ],
              ),
            ],
          );
        },
      );
}
