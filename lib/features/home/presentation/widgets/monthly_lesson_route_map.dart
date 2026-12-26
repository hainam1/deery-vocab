import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../providers/daily_lesson_provider.dart';
import 'lesson_route_map.dart';
import 'map_theme_button.dart';
import '../../../../core/i18n/tr.dart';

class MonthlyLessonRouteMap extends StatefulWidget {
  const MonthlyLessonRouteMap({
    super.key,
    required this.nodes,
    required this.today,
    required this.onOpen,
    this.loadout = const {},
    this.corner,
  });

  final List<DailyLessonNode> nodes;
  final DateTime today;
  final ValueChanged<DailyLessonNode> onOpen;
  final Map<String, String> loadout;

  /// See [LessonRouteMap.corner].
  final Widget? corner;

  @override
  State<MonthlyLessonRouteMap> createState() => _MonthlyLessonRouteMapState();
}

class _MonthlyLessonRouteMapState extends State<MonthlyLessonRouteMap> {
  static const _arrowWidth = 52.0;
  static const _gap = 12.0;

  int? _page;

  void _goToPage(int page) {
    setState(() => _page = page);
  }

  @override
  void didUpdateWidget(covariant MonthlyLessonRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nodes.isNotEmpty &&
        widget.nodes.isNotEmpty &&
        (oldWidget.nodes.first.day.month != widget.nodes.first.day.month ||
            oldWidget.nodes.first.day.year != widget.nodes.first.day.year)) {
      _page = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final days =
        widget.nodes.where((node) => !node.day.isAfter(widget.today)).toList();
    final month = days.isEmpty ? widget.today : days.first.day;
    final lastPage = days.isEmpty
        ? 0
        : (days.map((day) => day.day.day).reduce((a, b) => a > b ? a : b) -
                1) ~/
            7;
    final page = (_page ?? lastPage).clamp(0, lastPage);
    final monthLength = DateTime.utc(month.year, month.month + 1, 0).day;
    final firstDay = (page * 7 + 1).clamp(1, monthLength - 6);
    final pageDays = widget.nodes
        .where(
            (node) => node.day.day >= firstDay && node.day.day < firstDay + 7)
        .toList();
    final photographed = days.where((node) => node.photoCount > 0).length;
    final map = LessonRouteMap(
      nodes: pageDays,
      showDates: true,
      includeFutureDays: true,
      today: widget.today,
      onOpen: widget.onOpen,
      loadout: widget.loadout,
      corner: widget.corner,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEDF3E4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.ink, width: 1.8),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(tr('Tháng {0}/{1}', [month.month, month.year]),
                  style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w900)),
              Text(tr('{0}/{1} ngày có ảnh', [photographed, days.length]),
                  style: const TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Flexible(
          child: LessonMapFrame(
            key: const Key('home-monthly-map-viewport'),
            maxWidth: 860,
            child: map,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          // Between the arrows while its name fits there, else below them.
          final between = constraints.maxWidth - 2 * (_arrowWidth + _gap) >=
              MapThemeButton.widthFor(context);
          final arrows = Row(children: [
            SizedBox(
              width: _arrowWidth,
              child: StickerButton(
                key: const Key('home-monthly-map-previous'),
                icon: const Icon(Icons.chevron_left_rounded, size: 28),
                semanticLabel: tr('7 ngày trước'),
                minHeight: 48,
                onPressed: page > 0 ? () => _goToPage(page - 1) : null,
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(
              child: between ? const MapThemeButton() : const SizedBox(),
            ),
            const SizedBox(width: _gap),
            SizedBox(
              width: _arrowWidth,
              child: StickerButton(
                key: const Key('home-monthly-map-next'),
                icon: const Icon(Icons.chevron_right_rounded, size: 28),
                semanticLabel: tr('7 ngày sau'),
                minHeight: 48,
                onPressed: page < lastPage ? () => _goToPage(page + 1) : null,
              ),
            ),
          ]);
          if (between) return arrows;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            arrows,
            const SizedBox(height: 14),
            const MapThemeButton(),
          ]);
        }),
      ],
    );
  }
}
