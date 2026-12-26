import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/navigation/bottom_nav_bar.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/art/map_art.dart';
import '../../../pet_shop/presentation/widgets/learning_map_art.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../providers/daily_lesson_provider.dart';
import '../../../../core/i18n/tr.dart';

/// Fit the whole route above the phone navigation without scaling down taps.
class LessonMapFrame extends StatelessWidget {
  const LessonMapFrame({
    super.key,
    required this.child,
    this.maxWidth = double.infinity,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      var width = math.min(maxWidth, constraints.maxWidth);
      if (!SideNavScope.of(context)) {
        // Home scrolls vertically. A bounded column also reserves room for
        // the month header and paging buttons before laying out the route.
        final available = math.min(
          constraints.maxHeight,
          MediaQuery.sizeOf(context).height - BottomNavBar.contentHeight - 64,
        );
        width = math.min(width, available * mapArtSize.aspectRatio);
        final footer = _buttonSize(width) / 2 + _labelHeight(context) + 12;
        final lastStop = mapStops.last.dy / mapArtSize.width;
        final fit = math.min(width, (available - footer) / lastStop);
        // Keep the stops separated even in a short landscape window.
        width = math.max(220.0, fit);
      }
      return Center(
        heightFactor: 1,
        child: Container(
          width: width,
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.ink, width: 2.2),
          ),
          child: child,
        ),
      );
    });
  }
}

double _buttonSize(double width) => (width * .153).clamp(48.0, 90.0);

double _labelHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(12) * 1.5 + 10;

/// Up to seven days on one themed map, the most recent at the top. A shorter
/// week shows the lower part of the same map, so it grows day by day.
class LessonRouteMap extends StatelessWidget {
  const LessonRouteMap({
    super.key,
    required this.nodes,
    required this.today,
    required this.onOpen,
    this.includeFutureDays = false,
    this.showDates = false,
    this.loadout = const {},
    this.corner,
  }) : assert(nodes.length <= 7);

  final List<DailyLessonNode> nodes;
  final DateTime today;
  final ValueChanged<DailyLessonNode> onOpen;
  final bool includeFutureDays;
  final bool showDates;

  /// Chooses the map, and the pet that waits beside today when there is one.
  final Map<String, String> loadout;

  /// A small button in the lower left corner, the one no stop comes near.
  final Widget? corner;

  @override
  Widget build(BuildContext context) {
    final days = nodes
        .where((node) => includeFutureDays || !node.day.isAfter(today))
        .toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final unit = width / mapArtSize.width;
      final stops = mapStops.sublist(7 - days.length.clamp(1, 7));
      final top = stops.first.dy - mapStops.first.dy;
      final buttonSize = _buttonSize(width);
      final nodeWidth = buttonSize > 70 ? buttonSize + 6 : 76.0;
      final points = [
        for (final stop in stops) Offset(stop.dx, stop.dy - top) * unit,
      ];
      // Large text needs room below the last stop.
      final height = math.max(
        (mapArtSize.height - top) * unit,
        points.last.dy + buttonSize / 2 + _labelHeight(context) + 12,
      );
      final todayIndex = days.indexWhere((node) => node.day == today);
      return Container(
        key: const Key('home-lesson-map-grid'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: LearningMapArt(
                  key: const Key('home-map-background'),
                  mapId: loadout['map'] ?? 'map_forest',
                  top: top,
                ),
              ),
              if (todayIndex >= 0 && loadout['pet'] != null)
                _petAt(points[todayIndex], width, buttonSize),
              for (var i = 0; i < days.length; i++)
                Positioned(
                  left: points[i].dx - nodeWidth / 2,
                  top: points[i].dy - buttonSize / 2,
                  width: nodeWidth,
                  child: _RouteDay(
                    node: days[i],
                    isToday: i == todayIndex,
                    pinBeside: points[i].dy < buttonSize / 2 + 28,
                    isFuture: days[i].day.isAfter(today),
                    index: i + 1,
                    total: days.length,
                    showDates: showDates,
                    buttonSize: buttonSize,
                    onTap: () => onOpen(days[i]),
                  ),
                ),
              if (corner case final corner?)
                Positioned(left: 10, bottom: 14, child: corner),
            ],
          ),
        ),
      );
    });
  }

  /// The pet stands on the roomier side of today's stop.
  Widget _petAt(Offset stop, double width, double buttonSize) {
    final size = buttonSize * 1.5;
    final toRight = stop.dx < width * .6;
    return Positioned(
      left: toRight
          ? stop.dx + buttonSize * .56
          : stop.dx - buttonSize * .56 - size,
      top: math.max(0.0, stop.dy + buttonSize * .62 - size),
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: PetStage(
          key: const Key('home-map-pet'),
          loadout: loadout,
          showBackground: false,
        ),
      ),
    );
  }
}

class _RouteDay extends StatelessWidget {
  const _RouteDay({
    required this.node,
    required this.isToday,
    required this.pinBeside,
    required this.isFuture,
    required this.index,
    required this.total,
    required this.showDates,
    required this.buttonSize,
    required this.onTap,
  });

  final DailyLessonNode node;
  final bool isToday;
  final bool pinBeside;
  final bool isFuture;
  final int index;
  final int total;
  final bool showDates;
  final double buttonSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = node.photoCount == 0;
    final failed = node.status == DailyLessonStatus.syncFailed;
    // Today can still get a photo, so it is not locked.
    final empty = locked && isToday;
    final color = empty
        ? AppColors.softWhite
        : isFuture
            ? const Color(0xFFF1F1EE)
            : locked
                ? const Color(0xFFE5E5E5)
                : AppColors.duoGreen;
    final symbol = empty
        ? Icons.add_a_photo_rounded
        : locked
            ? Icons.lock_rounded
            : failed
                ? Icons.warning_rounded
                : isToday
                    ? Icons.menu_book_rounded
                    : Icons.laptop_chromebook_rounded;
    final statusLabel = isFuture
        ? tr('Chưa tới ngày học')
        : switch (node.status) {
            DailyLessonStatus.noData => tr('Chụp thêm ảnh để mở'),
            DailyLessonStatus.ready => tr('Sẵn sàng học'),
            DailyLessonStatus.inProgress => tr('Đang học'),
            DailyLessonStatus.pendingSync => tr('Chờ đồng bộ'),
            DailyLessonStatus.syncFailed => tr('Đồng bộ lỗi'),
            DailyLessonStatus.completed => tr('Đã hoàn thành'),
            DailyLessonStatus.expired => tr('Đã quá hạn'),
          };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: tr('{0}/{1}, {2}, {3}/{4} từ', [
            node.day.day,
            node.day.month,
            statusLabel,
            node.validWords,
            node.targetWords
          ]),
          child: Tooltip(
            message: tr('{0}/{1}: {2}/{3} từ', [
              node.day.day,
              node.day.month,
              node.validWords,
              node.targetWords
            ]),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                SizedBox.square(
                  dimension: buttonSize,
                  child: StickerButton(
                    key: Key('home-lesson-node-${node.day.year}-'
                        '${node.day.month.toString().padLeft(2, '0')}-'
                        '${node.day.day.toString().padLeft(2, '0')}'),
                    onPressed: isFuture ? null : onTap,
                    semanticLabel:
                        '${node.day.day}/${node.day.month}, $statusLabel',
                    surfaceColor: color,
                    edgeColor: const Color(0xFFBDBDB8),
                    borderColor: AppColors.ink,
                    radius: 999,
                    minHeight: buttonSize,
                    expand: true,
                    padding: EdgeInsets.zero,
                    icon: Icon(symbol,
                        size: 27,
                        color: isFuture
                            ? const Color(0xFFA9A9A3)
                            : locked && !empty
                                ? AppColors.mutedInk
                                : AppColors.ink),
                  ),
                ),
                if (isToday)
                  Positioned(
                      top: pinBeside ? -8 : -28,
                      left: pinBeside ? -16 : null,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFFF7850),
                        size: 34,
                        shadows: [
                          Shadow(color: AppColors.ink, blurRadius: 1.5),
                          Shadow(color: Colors.white, blurRadius: 5),
                        ],
                      )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
          decoration: BoxDecoration(
            color: isToday ? AppColors.yellow : AppColors.softWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.ink, width: 1.8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              showDates ? '${node.day.day}/${node.day.month}' : '$index/$total',
              maxLines: 1,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
