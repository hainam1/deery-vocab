import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/motion/ambient_motion.dart';
import '../../../../shared/motion/still_picture.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/gold_coin_icon.dart';
import '../../../pet_shop/presentation/art/accessory_art.dart';
import '../../../pet_shop/presentation/art/ink_canvas.dart';
import '../../domain/weekly_yuzu_leaderboard.dart';
import '../../domain/yuzu_leaderboard_period.dart';
import '../../../../core/i18n/tr.dart';

typedef MiniLeaderboardEntry = WeeklyYuzuLeaderboardEntry;

class MiniLeaderboardPodium extends StatelessWidget {
  const MiniLeaderboardPodium({
    super.key,
    required this.entries,
    this.onTap,
    this.showEveryone = false,
    this.ownerId,
    this.lastUpdatedAt,
    this.isOffline = false,
    this.period = YuzuLeaderboardPeriod.total,
    this.onPeriodChanged,
    this.isLoading = false,
    this.hasError = false,
  });

  final List<WeeklyYuzuLeaderboardEntry> entries;
  final String? ownerId;
  final DateTime? lastUpdatedAt;
  final bool isOffline;

  /// Opens the full ranking; null where the card already is the full ranking.
  final VoidCallback? onTap;

  /// Lists every place below the podium instead of only the owner's.
  final bool showEveryone;
  final YuzuLeaderboardPeriod period;
  final ValueChanged<YuzuLeaderboardPeriod>? onPeriodChanged;
  final bool isLoading;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final ranked = [...entries]..sort((left, right) {
        final score = right.weeklyYuzu.compareTo(left.weeklyYuzu);
        if (score != 0) return score;
        if (left.userId == right.userId) return 0;
        if (left.userId == ownerId) return -1;
        if (right.userId == ownerId) return 1;
        return left.userId.compareTo(right.userId);
      });
    final topThree = ranked.take(3).toList(growable: false);
    final podiumEntries = <WeeklyYuzuLeaderboardEntry?>[
      topThree.length > 1 ? topThree[1] : null,
      topThree.isNotEmpty ? topThree[0] : null,
      topThree.length > 2 ? topThree[2] : null,
    ];
    const podiumPlaces = [2, 1, 3];
    final below = [
      for (final (index, entry) in ranked.indexed)
        if (index >= 3 && (showEveryone || entry.userId == ownerId))
          (index + 1, entry),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;
        return Semantics(
          button: onTap != null,
          label: onTap == null
              ? null
              : tr('Mở bảng xếp hạng bạn bè {0}',
                  [tr(period.label).toLowerCase()]),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                boxShadow: const [
                  BoxShadow(color: AppColors.ink, offset: Offset(3, 3)),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('home-mini-leaderboard'),
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(26),
                  child: Ink(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: AppColors.ink, width: 2.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: compact ? 28 : 36,
                              height: compact ? 28 : 36,
                              decoration: BoxDecoration(
                                color: AppColors.coral,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: AppColors.ink, width: 2),
                              ),
                              child: Icon(
                                Icons.emoji_events_rounded,
                                color: AppColors.ink,
                                size: compact ? 17 : 22,
                              ),
                            ),
                            SizedBox(width: compact ? 6 : 9),
                            Expanded(
                              child: Text(
                                onTap == null
                                    ? tr('Bảng Xếp Hạng')
                                    : tr('Bảng Xếp Hạng Bạn Bè'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: compact
                                      ? 14
                                      : constraints.maxWidth < 500
                                          ? 18
                                          : 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * .28),
                              child: PopupMenuButton<YuzuLeaderboardPeriod>(
                                key: const Key(
                                    'home-leaderboard-period-selector'),
                                tooltip: tr('Chọn thời gian xếp hạng'),
                                position: PopupMenuPosition.under,
                                offset: const Offset(0, -8),
                                constraints: BoxConstraints.tightFor(
                                  width: compact ? 96 : 112,
                                ),
                                elevation: 2,
                                menuPadding: EdgeInsets.zero,
                                color: AppColors.softWhite,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.only(
                                    bottomLeft: Radius.circular(14),
                                    bottomRight: Radius.circular(14),
                                  ),
                                  side: BorderSide(
                                    color: AppColors.ink,
                                    width: 2,
                                  ),
                                ),
                                onSelected: onPeriodChanged,
                                itemBuilder: (_) => [
                                  for (final option
                                      in YuzuLeaderboardPeriod.values)
                                    PopupMenuItem(
                                      value: option,
                                      height: 40,
                                      padding: EdgeInsets.zero,
                                      child: Semantics(
                                        selected: option == period,
                                        child: Container(
                                          key: Key(
                                              'home-leaderboard-period-${option.name}'),
                                          width: double.infinity,
                                          constraints: const BoxConstraints(
                                            minHeight: 40,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          color: option == period
                                              ? AppColors.yellow
                                              : AppColors.softWhite,
                                          child: Text(
                                            tr(option.label),
                                            style: TextStyle(
                                              color: AppColors.ink,
                                              fontSize: 12,
                                              fontWeight: option == period
                                                  ? FontWeight.w900
                                                  : FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 8 : 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.yellow,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.ink,
                                        width: 1.5,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: AppColors.ink,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        GoldCoinIcon(size: compact ? 15 : 24),
                                        const SizedBox(width: 5),
                                        Text(
                                          tr(period.label),
                                          maxLines: 1,
                                          style: TextStyle(
                                            color: AppColors.ink,
                                            fontSize: compact ? 11 : 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: compact ? 16 : 22,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (isOffline)
                          Text(
                            lastUpdatedAt == null
                                ? tr('Đang offline · chưa có dữ liệu đã lưu')
                                : tr('Đang offline · cập nhật lần cuối {0}',
                                    [_formatTime(lastUpdatedAt!)]),
                            key: const Key('home-leaderboard-offline-label'),
                            style: TextStyle(
                              color: AppColors.mutedInk,
                              fontSize: compact ? 11 : 13,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        else if (lastUpdatedAt != null)
                          Text(
                            tr('Cập nhật {0}', [_formatTime(lastUpdatedAt!)]),
                            style: TextStyle(
                              color: AppColors.mutedInk,
                              fontSize: compact ? 11 : 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (topThree.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              isLoading
                                  ? tr('Đang tải bảng xếp hạng…')
                                  : hasError
                                      ? tr(
                                          'Không tải được bảng xếp hạng. Hãy thử lại sau.')
                                      : tr('Chưa có điểm {0} đã xác nhận.',
                                          [tr(period.label).toLowerCase()]),
                              key: const Key('home-leaderboard-empty'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.mutedInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        else
                          _PodiumStage(
                            key: ValueKey(period),
                            places: [
                              for (final (index, place) in podiumPlaces.indexed)
                                _PodiumPlace(
                                  entry: podiumEntries[index],
                                  isOwner:
                                      podiumEntries[index]?.userId == ownerId,
                                  place: place,
                                ),
                            ],
                          ),
                        for (final (place, entry) in below)
                          _RankRow(
                            entry: entry,
                            place: place,
                            isOwner: entry.userId == ownerId,
                            coinsToPodium: entry.userId == ownerId
                                ? topThree.last.weeklyYuzu - entry.weeklyYuzu
                                : null,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

String _nameOf(WeeklyYuzuLeaderboardEntry entry, bool isOwner) =>
    isOwner ? tr('Bạn ({0})', [entry.displayName]) : entry.displayName;

/// Sunrays, fireworks and the floor the three blocks stand on.
class _PodiumStage extends StatelessWidget {
  const _PodiumStage({super.key, required this.places});

  final List<Widget> places;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 6),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 2.2),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: StillPicture(
                subject: 'podium-stage',
                child: CustomPaint(painter: _StagePainter()),
              ),
            ),
            const Positioned.fill(child: _Fireworks()),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(flex: 10, child: places[0]),
                  Expanded(flex: 12, child: places[1]),
                  Expanded(flex: 10, child: places[2]),
                ],
              ),
            ),
          ],
        ),
      );
}

class _StagePainter extends CustomPainter {
  const _StagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xFFBFE7FB));
    final center = Offset(size.width / 2, size.height * .56);
    final reach = size.longestSide;
    final rays = Path();
    for (var i = 0; i < 12; i++) {
      final from = i * math.pi / 6 - .13;
      rays
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + math.cos(from) * reach,
            center.dy + math.sin(from) * reach)
        ..lineTo(center.dx + math.cos(from + .26) * reach,
            center.dy + math.sin(from + .26) * reach)
        ..close();
    }
    canvas.drawPath(rays, Paint()..color = const Color(0xFFDDF3FE));
  }

  @override
  bool shouldRepaint(_StagePainter old) => false;
}

/// Confetti that keeps falling and rockets that burst in turn, behind the
/// blocks so no name or score is ever covered.
class _Fireworks extends StatefulWidget {
  const _Fireworks();

  @override
  State<_Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<_Fireworks> with AmbientMotion {
  static const _secondsPerLoop = 12;
  final _loop = ValueNotifier<double>(0);

  @override
  void onAmbientTick(double seconds) =>
      _loop.value = (_loop.value + seconds / _secondsPerLoop) % 1;

  @override
  void onAmbientStop() => _loop.value = 0;

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          key: const ValueKey('podium-fireworks'),
          painter: _FireworksPainter(_loop),
        ),
      );
}

class _FireworksPainter extends CustomPainter {
  const _FireworksPainter(this.loop) : super(repaint: loop);

  final ValueNotifier<double> loop;

  static const _colors = [
    AppColors.coral,
    AppColors.yellow,
    AppColors.mint,
    AppColors.lavender,
    AppColors.blue,
  ];

  /// Where a rocket bursts, and when in the loop.
  static const _bursts = [
    (.14, .20, .04),
    (.84, .16, .20),
    (.30, .13, .37),
    (.92, .30, .53),
    (.08, .34, .69),
    (.70, .14, .85),
  ];
  static const _burstLength = .14;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = loop.value;
    _paintConfetti(canvas, size, t);
    for (final (i, (x, y, start)) in _bursts.indexed) {
      final age = (t - start) / _burstLength;
      if (age <= 0 || age >= 1) continue;
      _paintBurst(canvas, Offset(x * size.width, y * size.height),
          (size.shortestSide * .19).clamp(24.0, 58.0), age, i);
    }
  }

  // Every speed is a whole number of rounds per loop, so the end of the loop
  // meets its beginning without a jump.
  void _paintConfetti(Canvas canvas, Size size, double t) {
    final count = (size.width / 22).round().clamp(14, 40);
    const golden = .6180339887;
    for (var i = 0; i < count; i++) {
      final fall = (i * golden + t * (2 + i % 2)) % 1;
      final sway = math.sin(2 * math.pi * (t * (3 + i % 3) + i * .37));
      final x = (i + .5) / count * size.width + sway * 9;
      final turn = 2 * math.pi * (t * (i.isEven ? 3 : -4) + i * .21);
      // A piece seen from the side looks narrower: that is the flutter.
      final flutter =
          .35 + .65 * math.cos(2 * math.pi * (t * 8 + i * .13)).abs();
      canvas
        ..save()
        ..translate(x, -10 + fall * (size.height + 20))
        ..rotate(turn);
      InkCanvas(canvas, stroke: 1.2).box(
          Rect.fromCenter(center: Offset.zero, width: 9, height: 6 * flutter),
          1,
          _colors[i % _colors.length]);
      canvas.restore();
    }
  }

  void _paintBurst(
      Canvas canvas, Offset center, double radius, double age, int seed) {
    final spread = Curves.easeOutCubic.transform(age) * radius;
    final fade = age < .55 ? 1.0 : (1 - age) / .45;
    final color = _colors[seed % _colors.length];
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 + seed * .3;
      final reach = i.isEven ? spread : spread * .62;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final drop = Offset(0, radius * .45 * age * age);
      final tip = center + direction * reach + drop;
      final tail = center + direction * reach * .66 + drop * .8;
      for (final (paintColor, width) in [
        (AppColors.ink, 5.0),
        (i.isEven ? color : AppColors.softWhite, 2.8),
      ]) {
        canvas.drawLine(
          tail,
          tip,
          Paint()
            ..color = paintColor.withValues(alpha: fade)
            ..strokeWidth = width * (1 - age * .35)
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => old.loop != loop;
}

class _PodiumPlace extends StatelessWidget {
  const _PodiumPlace({
    required this.entry,
    required this.isOwner,
    required this.place,
  });

  final WeeklyYuzuLeaderboardEntry? entry;
  final bool isOwner;
  final int place;

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final (color, blockHeight, avatarSize) = switch (place) {
      1 => (AppColors.yellow, 96.0, 62.0),
      2 => (const Color(0xFF8ED0FB), 72.0, 52.0),
      _ => (const Color(0xFFFFAF94), 56.0, 48.0),
    };
    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxWidth < 100;
      final scale = box.maxWidth >= 240 ? 1.5 : 1.0;
      final size = compact ? avatarSize * .82 : avatarSize * scale;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (place == 1)
            CustomPaint(
              size: Size(size * .72, size * .42),
              painter: const _CrownPainter(),
            ),
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: entry == null ? const Color(0xFFE4E5E8) : color,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2.4),
            ),
            child: entry == null
                ? Icon(Icons.person_add_alt_1_rounded,
                    color: AppColors.mutedInk, size: size * .5)
                : FittedBox(
                    child: AppUserAvatar(
                      avatarUrl: entry.avatarUrl,
                      size: size,
                      borderWidth: 1.6,
                    ),
                  ),
          ),
          const SizedBox(height: 5),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: isOwner && entry != null
                  ? AppColors.lime
                  : AppColors.softWhite,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.ink, width: 1.8),
            ),
            child: Text(
              entry == null ? tr('Chờ bạn') : _nameOf(entry, isOwner),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: compact ? 12 : 13.5 * (scale + 1) / 2,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 6),
          _RisingBlock(
            place: place,
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: blockHeight * scale),
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              decoration: BoxDecoration(
                color: color,
                border: const Border(
                  top: BorderSide(color: AppColors.ink, width: 2.4),
                  left: BorderSide(color: AppColors.ink, width: 2.4),
                  right: BorderSide(color: AppColors.ink, width: 2.4),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    '$place',
                    key: Key('home-podium-rank-$place'),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: (place == 1 ? 34 : 26) * scale,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),
                  if (entry != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _Score(
                          value: entry.weeklyYuzu, size: 17 * (scale + 1) / 2),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// Pushes a block up from the floor, third place first.
class _RisingBlock extends StatelessWidget {
  const _RisingBlock({required this.place, required this.child});

  final int place;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: .3, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: 820 - place * 120),
        curve: Curves.easeOutBack,
        builder: (_, factor, child) => ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: factor,
            child: child,
          ),
        ),
        child: child,
      );
}

/// The shop's crown, so a champion looks like part of the same world.
class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final frame = accessoryFrames['acc_crown']!;
    final scale =
        math.min(size.width / frame.width, size.height / frame.height);
    canvas
      ..translate(size.width / 2, size.height)
      ..scale(scale)
      ..translate(-frame.center.dx, -frame.bottom);
    paintAccessoryIcon(InkCanvas(canvas), 'acc_crown');
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

class _Score extends StatelessWidget {
  const _Score({required this.value, required this.size});

  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoldCoinIcon(size: size + 2),
          const SizedBox(width: 4),
          Text(
            '$value',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: size,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
}

/// A place below the podium.
class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.entry,
    required this.place,
    required this.isOwner,
    required this.coinsToPodium,
  });

  final WeeklyYuzuLeaderboardEntry entry;
  final int place;
  final bool isOwner;

  /// Shown to the owner only: how far third place is.
  final int? coinsToPodium;

  @override
  Widget build(BuildContext context) => Container(
        key: Key('home-leaderboard-row-$place'),
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isOwner ? const Color(0xFFE6F7C6) : AppColors.softWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.ink, width: 1.8),
        ),
        child: Row(
          children: [
            Text(
              '$place',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 10),
            AppUserAvatar(avatarUrl: entry.avatarUrl, size: 34),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nameOf(entry, isOwner),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (coinsToPodium case final coins?)
                    Text(
                      tr('Thêm {0} xu để vào top 3', [coins]),
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _Score(value: entry.weeklyYuzu, size: 15),
          ],
        ),
      );
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(local.day)}/${twoDigits(local.month)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}
