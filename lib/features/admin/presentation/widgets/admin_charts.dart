import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import 'admin_ui.dart';

/// One measure over the days of a [DayChart].
class DaySeries {
  const DaySeries(this.name, this.color, this.values);

  final String name;
  final Color color;
  final List<num> values;
}

enum DayChartForm { lines, columns }

/// A chart by day: lines for a trend, stacked columns for amounts. Pointing at
/// a day shows its values, and every chart can be read as a table.
class DayChart extends StatefulWidget {
  const DayChart({
    super.key,
    required this.title,
    this.note,
    required this.days,
    required this.series,
    this.form = DayChartForm.lines,
    this.height = 210,
  });

  final String title;
  final String? note;
  final List<DateTime> days;
  final List<DaySeries> series;
  final DayChartForm form;
  final double height;

  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<DayChart> {
  static const _axisWidth = 44.0;

  bool _asTable = false;
  int? _pointed;

  void _point(double x, double width) {
    final count = widget.days.length;
    if (count == 0) return;
    final plot = width - _axisWidth;
    final index = ((x - _axisWidth) / plot * count).floor().clamp(0, count - 1);
    if (index != _pointed) setState(() => _pointed = index);
  }

  @override
  Widget build(BuildContext context) {
    final pointed =
        _pointed != null && _pointed! < widget.days.length ? _pointed : null;
    return AdminCard(
      title: widget.title,
      note: widget.note,
      trailing: IconButton(
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        tooltip: _asTable ? tr('Xem biểu đồ') : tr('Xem dạng bảng'),
        onPressed: () => setState(() => _asTable = !_asTable),
        icon: Icon(
          _asTable ? Icons.show_chart_rounded : Icons.table_rows_rounded,
          size: 20,
          color: AdminColors.muted,
        ),
      ),
      child: _asTable
          ? _table()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.series.length > 1) ...[
                  ChartLegend(series: widget.series),
                  const SizedBox(height: 10),
                ],
                LayoutBuilder(
                  builder: (context, box) => Semantics(
                    label: _summary(),
                    child: MouseRegion(
                      onHover: (event) =>
                          _point(event.localPosition.dx, box.maxWidth),
                      onExit: (_) => setState(() => _pointed = null),
                      child: GestureDetector(
                        onTapDown: (details) =>
                            _point(details.localPosition.dx, box.maxWidth),
                        onHorizontalDragUpdate: (details) =>
                            _point(details.localPosition.dx, box.maxWidth),
                        child: SizedBox(
                          height: widget.height,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _DayChartPainter(
                                    days: widget.days,
                                    series: widget.series,
                                    form: widget.form,
                                    pointed: pointed,
                                    axisWidth: _axisWidth,
                                    textStyle: DefaultTextStyle.of(context)
                                        .style
                                        .merge(AdminText.muted)
                                        .copyWith(fontSize: 11.5),
                                  ),
                                ),
                              ),
                              if (pointed != null)
                                _tooltip(pointed, box.maxWidth),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _tooltip(int index, double width) {
    final step = (width - _axisWidth) / widget.days.length;
    final x = _axisWidth + step * (index + .5);
    final onRight = x < width / 2;
    return Positioned(
      top: 0,
      left: onRight ? x + 10 : null,
      right: onRight ? null : width - x + 10,
      child: IgnorePointer(
        child: Container(
          key: const Key('chart-tooltip'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AdminColors.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AdminColors.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(shortDay(widget.days[index]), style: AdminText.muted),
              for (final series in widget.series)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Swatch(series.color),
                    const SizedBox(width: 6),
                    Text(
                      groupedNumber(series.values[index]),
                      style: AdminText.figure,
                    ),
                    const SizedBox(width: 6),
                    Text(series.name, style: AdminText.muted),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _summary() => [
        widget.title,
        for (final series in widget.series)
          '${series.name}: ${groupedNumber(series.values.fold<num>(0, (a, b) => a + b))}',
      ].join('. ');

  Widget _table() => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.height + 60),
        child: SingleChildScrollView(
          child: Table(
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: const TableBorder(
              horizontalInside: BorderSide(color: AdminColors.line),
            ),
            children: [
              TableRow(
                children: [
                  _cell(tr('Ngày'), AdminText.muted),
                  for (final series in widget.series)
                    _cell(series.name, AdminText.muted, end: true),
                ],
              ),
              for (var i = widget.days.length - 1; i >= 0; i--)
                TableRow(
                  children: [
                    _cell(shortDay(widget.days[i]), AdminText.figure),
                    for (final series in widget.series)
                      _cell(
                        groupedNumber(series.values[i]),
                        AdminText.figure,
                        end: true,
                      ),
                  ],
                ),
            ],
          ),
        ),
      );

  Widget _cell(String text, TextStyle style, {bool end = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Text(
          text,
          style: style,
          textAlign: end ? TextAlign.end : TextAlign.start,
        ),
      );
}

String shortDay(DateTime day) => '${day.day}/${day.month}';

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.series});

  final List<DaySeries> series;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          for (final item in series)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Swatch(item.color),
                const SizedBox(width: 6),
                Text(item.name, style: AdminText.muted),
              ],
            ),
        ],
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      );
}

/// A round step so the axis reads 0, 20, 40 and never 0, 17, 34.
@visibleForTesting
num axisStep(num top) {
  if (top <= 4) return 1;
  final raw = top / 4;
  final size = pow(10, (log(raw) / ln10).floor());
  for (final step in [1, 2, 5, 10]) {
    if (step * size >= raw) return step * size;
  }
  return 10 * size;
}

String _axisText(num value) => value >= 1000000
    ? '${groupedNumber(value / 1000000, decimals: value % 1000000 == 0 ? 0 : 1)}M'
    : value >= 1000
        ? '${groupedNumber(value / 1000, decimals: value % 1000 == 0 ? 0 : 1)}K'
        : groupedNumber(value);

class _DayChartPainter extends CustomPainter {
  const _DayChartPainter({
    required this.days,
    required this.series,
    required this.form,
    required this.pointed,
    required this.axisWidth,
    required this.textStyle,
  });

  final List<DateTime> days;
  final List<DaySeries> series;
  final DayChartForm form;
  final int? pointed;
  final double axisWidth;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final plot = Rect.fromLTRB(axisWidth, 8, size.width, size.height - 22);
    num highest = 0;
    for (var i = 0; i < days.length; i++) {
      final values = series.map((line) => line.values[i]);
      highest = max(
        highest,
        form == DayChartForm.columns
            ? values.fold<num>(0, (a, b) => a + b)
            : values.reduce(max),
      );
    }
    final step = axisStep(highest);
    final top = max(1, (highest / step).ceil()) * step;
    double y(num value) => plot.bottom - plot.height * (value / top);
    final slot = plot.width / days.length;
    double x(int index) => plot.left + slot * (index + .5);

    final grid = Paint()..color = AdminColors.line;
    for (num value = 0; value <= top; value += step) {
      final line = y(value).roundToDouble() + .5;
      canvas.drawLine(Offset(plot.left, line), Offset(plot.right, line), grid);
      _text(canvas, _axisText(value), Offset(plot.left - 8, line), end: true);
    }

    final every = max(1, (days.length * 46 / plot.width).ceil());
    // Counted back from today, so the last day always has its name.
    for (var i = days.length - 1; i >= 0; i -= every) {
      _text(canvas, shortDay(days[i]), Offset(x(i), size.height - 8));
    }

    if (pointed != null && form == DayChartForm.lines) {
      canvas.drawLine(
        Offset(x(pointed!), plot.top),
        Offset(x(pointed!), plot.bottom),
        Paint()..color = const Color(0xFFB5AC99),
      );
    }
    switch (form) {
      case DayChartForm.columns:
        _columns(canvas, plot, slot, x, y);
      case DayChartForm.lines:
        _lines(canvas, plot, x, y);
    }
  }

  void _columns(
    Canvas canvas,
    Rect plot,
    double slot,
    double Function(int) x,
    double Function(num) y,
  ) {
    final width = min(24.0, max(2.0, slot - max(2, slot * .28)));
    for (var i = 0; i < days.length; i++) {
      num base = 0;
      final last = series.lastIndexWhere((line) => line.values[i] > 0);
      for (final (index, line) in series.indexed) {
        final value = line.values[i];
        if (value <= 0) continue;
        final paint = Paint()
          ..color = line.color.withValues(
            alpha: pointed == null || pointed == i ? 1 : .45,
          );
        final bottom = y(base) - (base > 0 ? 2 : 0);
        final edge = min(y(base + value), bottom - 1);
        final radius = Radius.circular(index == last ? min(4, width / 2) : 0);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(x(i) - width / 2, edge, x(i) + width / 2, bottom),
            topLeft: radius,
            topRight: radius,
          ),
          paint,
        );
        base += value;
      }
    }
  }

  void _lines(
    Canvas canvas,
    Rect plot,
    double Function(int) x,
    double Function(num) y,
  ) {
    for (final line in series) {
      final path = Path()..moveTo(x(0), y(line.values[0]));
      for (var i = 1; i < days.length; i++) {
        path.lineTo(x(i), y(line.values[i]));
      }
      if (series.length == 1) {
        final area = Path.from(path)
          ..lineTo(x(days.length - 1), plot.bottom)
          ..lineTo(x(0), plot.bottom)
          ..close();
        canvas.drawPath(
          area,
          Paint()..color = line.color.withValues(alpha: .1),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      final dot = pointed ?? days.length - 1;
      final center = Offset(x(dot), y(line.values[dot]));
      canvas
        ..drawCircle(center, 6, Paint()..color = AdminColors.card)
        ..drawCircle(center, 4, Paint()..color = line.color);
    }
  }

  void _text(Canvas canvas, String text, Offset at, {bool end = false}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      at - Offset(end ? painter.width : painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(_DayChartPainter old) =>
      old.days != days ||
      old.series != series ||
      old.pointed != pointed ||
      old.textStyle != textStyle;
}

/// One line of a [RankBars].
class RankRow {
  const RankRow(this.name, this.value, {this.label, this.note});

  final String name;
  final num value;

  /// Shown in place of the plain value.
  final String? label;
  final String? note;
}

/// Amounts from large to small, each with its name and value, so it needs
/// neither a legend nor a table.
class RankBars extends StatelessWidget {
  const RankBars({
    super.key,
    required this.rows,
    this.color = AdminColors.blue,
    this.of,
  });

  final List<RankRow> rows;
  final Color color;

  /// The amount of a full bar; the largest value when left out.
  final num? of;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return AdminMessage(tr('Chưa có dữ liệu trong kỳ này.'));
    final full = max(1, of ?? rows.map((row) => row.value.abs()).reduce(max));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdminText.body,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      row.label ?? groupedNumber(row.value),
                      style: AdminText.figure,
                    ),
                    if (row.note != null) ...[
                      const SizedBox(width: 8),
                      Text(row.note!, style: AdminText.muted),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Container(
                  height: 8,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0ECE2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: FractionallySizedBox(
                    widthFactor: (row.value.abs() / full).clamp(0, 1),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How many people came back, darker for more. Text turns light on dark cells.
class ShareCell extends StatelessWidget {
  const ShareCell({super.key, required this.part, required this.whole});

  static const _ramp = [
    Color(0xFFEAF3FE),
    Color(0xFFCCE3FD),
    Color(0xFF9CC7F8),
    Color(0xFF5C9FEE),
    Color(0xFF257DE0),
    Color(0xFF0E3D7E),
  ];

  final int part;
  final int whole;

  @override
  Widget build(BuildContext context) {
    if (whole == 0) {
      return Tooltip(
        message: tr('Chưa đủ ngày để tính'),
        child: const Text('–', style: AdminText.muted),
      );
    }
    final share = part / whole;
    final shade = part == 0 ? 0 : (1 + share * 4.99).floor().clamp(1, 5);
    return Tooltip(
      message: tr('{0} trong {1} người', [part, whole]),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _ramp[shade],
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '${(100 * share).round()}%',
          style: AdminText.figure.copyWith(
            color: shade >= 4 ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}
