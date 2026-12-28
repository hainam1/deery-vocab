import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../mini_games/application/lesson_session_controller.dart';
import '../../../mini_games/application/lesson_source_builder.dart';
import '../../../mini_games/domain/lesson_session.dart';
import '../../../mini_games/presentation/providers/lesson_session_provider.dart';
import '../../../my_words/word_memory.dart';
import '../../../mini_games/presentation/providers/lesson_completion_sync_provider.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../../scene_sound/scene_sound_button.dart';
import '../../../scene_sound/scene_sounds.dart';
import '../../domain/daily_mission.dart';
import '../providers/daily_lesson_provider.dart';
import '../providers/daily_mission_provider.dart';
import 'lesson_route_map.dart';
import 'map_theme_button.dart';
import 'monthly_lesson_route_map.dart';
import 'home_map_date_filter_dialog.dart';
import '../../../../core/i18n/tr.dart';

/// Whether Home shows the whole map or only the last days of it.
final homeMapOpenProvider =
    NotifierProvider<HomeMapOpenNotifier, bool>(HomeMapOpenNotifier.new);

class HomeMapOpenNotifier extends Notifier<bool> {
  static const _key = 'home_map_open_v1';
  bool _chosen = false;

  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getBool(_key);
      if (saved != null && !_chosen) state = saved;
    } catch (_) {
      // Without the saved choice the map stays short.
    }
  }

  Future<void> set(bool open) async {
    _chosen = true;
    state = open;
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, open);
    } catch (_) {
      // The choice then lasts until the app closes.
    }
  }
}

/// The lesson of today, with what is still missing for it.
class HomeDailyTask extends ConsumerWidget {
  const HomeDailyTask({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The map below reports problems; the place here is kept while loading.
    final overview = ref.watch(homeDailyLessonProvider).valueOrNull;
    if (overview == null) return const SizedBox(height: 67);
    final currentMission = ref.watch(currentDailyMissionProvider);
    final userId = currentMission?.userId;
    final node = overview.todayNode;
    return _DailyTaskCard(
      node: node,
      session: userId == null || node.completedOnOtherDevice
          ? null
          : ref
              .watch(dailyLessonSessionProvider(
                  (userId: userId, missionDate: node.day)))
              .asData
              ?.value,
      onPressed: () => _openNode(
        context,
        node,
        ref: ref,
        userId: userId,
        currentMission: currentMission,
        isToday: true,
      ),
      onRetake: () => context.push('/scan'),
      onChooseSameDay: () => _openSameDayLibrary(context, node),
    );
  }
}

class LessonMapWindingPath extends ConsumerWidget {
  const LessonMapWindingPath({super.key});

  /// Days on the short map.
  static const _shortDays = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(homeDailyLessonProvider);
    final currentMission = ref.watch(currentDailyMissionProvider);
    final userId = currentMission?.userId;
    final loadout = ref.watch(petLoadoutProvider);
    return lesson.when(
      loading: () => const _LessonMapShell(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(
              key: Key('home-daily-lesson-loading'),
            ),
          ),
        ),
      ),
      error: (error, _) => _LessonMapShell(
        child: _LessonLoadError(
          onRetry: () => ref.invalidate(homeDailyLessonProvider),
        ),
      ),
      data: (overview) {
        void openMapDay(DailyLessonNode node) => _openNode(
              context,
              node,
              ref: ref,
              userId: userId,
              currentMission: currentMission,
              isToday: _sameDay(node.day, overview.today),
            );
        final sound = SceneSoundButton(
          key: const Key('home-map-sound'),
          kind: SceneSoundChoice.map,
          sceneryId: loadout['map'],
        );
        final monthly = overview.selection.period == LessonMapPeriod.month;
        final open = ref.watch(homeMapOpenProvider);
        final past = [
          for (final node in overview.nodes)
            if (!node.day.isAfter(overview.today)) node,
        ];
        return _LessonMapShell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(
                    tr('🗺️ Bản đồ Học tập'),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  )),
                  const SizedBox(width: 8),
                  _PeriodToggle(
                    onChooseDate: () async {
                      final result = await showDialog<
                          ({LessonMapPeriod period, DateTime day})>(
                        context: context,
                        builder: (_) => HomeMapDateFilterDialog(
                          selection: overview.selection,
                          today: overview.today,
                        ),
                      );
                      if (result == null || !context.mounted) return;
                      ref
                          .read(homeLessonMapPeriodProvider.notifier)
                          .setPeriod(result.period);
                      ref
                          .read(homeLessonMapAnchorProvider.notifier)
                          .goToDay(result.day);
                      // The chosen day may not be on the short map.
                      ref.read(homeMapOpenProvider.notifier).set(true);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (open && monthly)
                MonthlyLessonRouteMap(
                  key: ValueKey('month-map-${overview.selection.startDay}'),
                  nodes: overview.nodes,
                  today: overview.today,
                  onOpen: openMapDay,
                  loadout: loadout,
                  corner: sound,
                )
              else
                LessonMapFrame(
                  maxWidth: monthly ? 860 : double.infinity,
                  child: LessonRouteMap(
                    nodes: open || past.isEmpty
                        ? overview.nodes.take(7).toList()
                        : past.sublist(past.length > _shortDays
                            ? past.length - _shortDays
                            : 0),
                    showDates: monthly,
                    today: overview.today,
                    onOpen: openMapDay,
                    loadout: loadout,
                    corner: sound,
                  ),
                ),
              const SizedBox(height: 14),
              // The month map has it between its arrows.
              if (open && !monthly) ...[
                const MapThemeButton(),
                const SizedBox(height: 14),
              ],
              StickerButton(
                key: const Key('home-map-toggle'),
                label: open ? tr('Thu gọn bản đồ') : tr('Xem cả bản đồ'),
                icon: Icon(open
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
                minHeight: 48,
                fontSize: 15,
                expand: true,
                onPressed: () =>
                    ref.read(homeMapOpenProvider.notifier).set(!open),
              ),
              if (overview.usesDeviceTimeZoneFallback) ...[
                const SizedBox(height: 10),
                Text(
                  tr('Ngày học đang tạm theo múi giờ trên thiết bị. Ảnh luôn được xếp theo thời điểm chụp, không theo lúc xử lý xong.'),
                  key: const Key('home-timezone-fallback-note'),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DailyTaskCard extends StatelessWidget {
  const _DailyTaskCard({
    required this.node,
    required this.session,
    required this.onPressed,
    required this.onRetake,
    required this.onChooseSameDay,
  });

  final DailyLessonNode node;
  final LessonSession? session;
  final VoidCallback onPressed;
  final VoidCallback onRetake;
  final VoidCallback onChooseSameDay;

  @override
  Widget build(BuildContext context) {
    final status = _taskStatusPresentation(node, session);
    return Container(
      key: const Key('home-daily-task-card'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _lightSurface(status.color),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: ExpansionTile(
        key: const Key('home-daily-task-toggle'),
        tilePadding: EdgeInsets.zero,
        minTileHeight: 46,
        childrenPadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: AppColors.ink,
        collapsedIconColor: AppColors.ink,
        title: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              tr('Nhiệm vụ hôm nay'),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            _StatusPill(label: status.label, color: status.color),
          ],
        ),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Text(
                tr('{0}/{1} từ hợp lệ', [node.lessonWords, node.targetWords]),
                key: const Key('home-valid-word-count'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (node.reviewWords > 0)
                Text(
                  tr('Có {0} từ cũ để ôn lại.', [node.reviewWords]),
                  key: const Key('home-review-word-count'),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                key: const Key('home-daily-task-progress'),
                value: node.targetWords == 0
                    ? 0
                    : (node.lessonWords / node.targetWords).clamp(0, 1),
                minHeight: 9,
                borderRadius: BorderRadius.circular(99),
                backgroundColor: AppColors.softWhite,
                color: status.color,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    tr('Mục tiêu: {0} từ', [node.targetWords]),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    tr('Còn thiếu: {0} từ', [node.missingWords]),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if ((session?.mastery.completedCount ?? node.correctWords) >
                      0)
                    Text(
                      tr('Bài học: {0}/{1}', [
                        session?.mastery.completedCount ?? node.correctWords,
                        session?.mastery.totalCount ?? node.lessonWords
                      ]),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                node.projectedYuzu == 0
                    ? tr('Đạt mục tiêu để mở thưởng nhiệm vụ ngày.')
                    : tr('Phần thưởng dự kiến: {0} xu vàng',
                        [node.projectedYuzu]),
                key: const Key('home-projected-yuzu'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (node.exclusionReasons.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  tr('Chưa được tính:'),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                for (final reason in node.exclusionReasons.entries)
                  Text(
                    '• ${_reasonLabel(reason.key)}: ${reason.value}',
                    style: const TextStyle(
                      color: AppColors.mutedInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
              if (node.hasSystemPending) ...[
                const SizedBox(height: 8),
                Text(
                  tr('Ảnh đang xử lý không làm bạn bị phạt.'),
                  key: const Key('home-pending-processing-note'),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('home-daily-task-action'),
                onPressed: onPressed,
                icon: Icon(status.icon),
                label: Text(_actionLabel(node, session)),
                style: FilledButton.styleFrom(
                  backgroundColor: status.color,
                  foregroundColor: AppColors.ink,
                  disabledBackgroundColor:
                      AppColors.mutedInk.withValues(alpha: .2),
                  disabledForegroundColor: AppColors.mutedInk,
                  minimumSize: const Size.fromHeight(48),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              if (node.status == DailyLessonStatus.ready &&
                  node.reviewWords > 0 &&
                  session == null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('home-more-photos-action'),
                  onPressed: onRetake,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(tr('Chụp thêm từ mới')),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ],
              if (node.status == DailyLessonStatus.noData &&
                  node.photoCount > 0) ...[
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final actions = [
                      if (node.canRetake)
                        OutlinedButton.icon(
                          key: const Key('home-retake-photo-action'),
                          onPressed: onRetake,
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(tr('Chụp lại ảnh lỗi')),
                        ),
                      OutlinedButton.icon(
                        key: const Key('home-choose-same-day-action'),
                        onPressed: onChooseSameDay,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(tr('Chọn ảnh cùng ngày')),
                      ),
                    ];
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final action in actions)
                          SizedBox(
                            width: constraints.maxWidth < 430
                                ? constraints.maxWidth
                                : null,
                            height: 48,
                            child: action,
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _LessonMapShell extends StatelessWidget {
  const _LessonMapShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.onChooseDate});

  final VoidCallback onChooseDate;

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const Key('home-lesson-period-toggle'),
        width: 124,
        height: 48,
        child: StickerButton(
          text: tr('Lọc ngày'),
          icon: const Icon(Icons.calendar_month_rounded,
              color: Color(0xFF3897DC), size: 17),
          fontSize: 12,
          minHeight: 48,
          expand: true,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          onPressed: onChooseDate,
        ),
      );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _LessonLoadError extends StatelessWidget {
  const _LessonLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('home-daily-lesson-error'),
      children: [
        Text(
          tr('Chưa đọc được Photo Note trên máy.'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        TextButton(onPressed: onRetry, child: Text(tr('Thử lại'))),
      ],
    );
  }
}

Future<void> _openNode(
  BuildContext context,
  DailyLessonNode node, {
  required WidgetRef ref,
  required String? userId,
  required DailyMission? currentMission,
  required bool isToday,
}) async {
  switch (node.status) {
    case DailyLessonStatus.noData:
      if (isToday) {
        context.push('/scan');
      } else {
        _showMessage(
            context, tr('Chỉ có thể bổ sung ảnh cho nhiệm vụ hôm nay.'));
      }
    case DailyLessonStatus.ready:
    case DailyLessonStatus.inProgress:
      if (userId == null) {
        _showMessage(context, tr('Cần đăng nhập để mở bài học.'));
        return;
      }
      final mission = currentMission;
      if (mission == null || mission.day != node.day) {
        _showMessage(
          context,
          tr('Nhiệm vụ ngày chưa sẵn sàng. Hãy thử lại sau ít giây.'),
        );
        return;
      }
      final key = (userId: userId, missionDate: node.day);
      final reviewWords = node.reviewWords == 0
          ? const <LessonReviewWord>[]
          : await _reviewWords(ref);
      if (!context.mounted) return;
      await context.push(
        '/lesson',
        extra: DailyLessonStartRequest(
          userId: userId,
          missionDate: node.day,
          photoNoteIds: node.photoNoteIds,
          reviewWords: reviewWords,
          targetWords: node.targetWords,
          ruleVersion: 'h3-rules-v1',
          startsAt: mission.startsAt,
          endsAt: mission.endsAt,
          nextDayEndsAt: mission.nextDayEndsAt,
          now: DateTime.now().toUtc(),
        ),
      );
      ref.invalidate(dailyLessonSessionProvider(key));
      ref.invalidate(homeDailyLessonProvider);
    case DailyLessonStatus.pendingSync:
      _showMessage(
        context,
        tr('Kết quả đã được lưu trên máy và sẽ tự đồng bộ khi có mạng.'),
      );
    case DailyLessonStatus.syncFailed:
      final resultId = node.completionResultId;
      if (userId == null || resultId == null) {
        _showMessage(context, tr('Chưa tìm thấy kết quả để thử đồng bộ lại.'));
        return;
      }
      try {
        await retryLessonCompletionSync(
          ref,
          userId: userId,
          resultId: resultId,
        );
        if (context.mounted) {
          _showMessage(context, tr('Đã đưa kết quả vào hàng đợi đồng bộ lại.'));
        }
      } catch (_) {
        if (context.mounted) {
          _showMessage(
              context, tr('Chưa thể thử lại. Kết quả vẫn được giữ trên máy.'));
        }
      }
    case DailyLessonStatus.completed:
      if (userId != null && node.completedOnOtherDevice) {
        if (node.photoNoteIds.isEmpty) {
          _showMessage(context, tr('Bạn đã học bài này trên thiết bị khác.'));
          return;
        }
        await context.push(
          '/lesson',
          extra: ReviewLessonStartRequest(
            userId: userId,
            photoNoteIds: node.photoNoteIds,
            maxItems: node.targetWords,
            now: DateTime.now().toUtc(),
          ),
        );
      } else if (userId != null) {
        final key = (userId: userId, missionDate: node.day);
        await context.push(
          '/lesson',
          extra: RewardedReplayLessonStartRequest(
            userId: userId,
            missionDate: node.day,
            targetWords: node.targetWords,
            now: DateTime.now().toUtc(),
          ),
        );
        ref.invalidate(dailyLessonSessionProvider(key));
        ref.invalidate(homeDailyLessonProvider);
      } else {
        _showMessage(context, tr('Cần đăng nhập để mở lại bài học.'));
      }
    case DailyLessonStatus.expired:
      if (node.photoNoteIds.isNotEmpty) {
        context.push('/storage/${node.photoNoteIds.first}');
      } else {
        _showMessage(context, tr('Ngày này chưa có Photo Note để mở lại.'));
      }
  }
}

/// The older words for a lesson, those that need practice most first.
Future<List<LessonReviewWord>> _reviewWords(WidgetRef ref) async {
  // Keeps it alive until it has answered.
  final waiting = ref.listenManual(wordsByNeedProvider, (_, __) {});
  try {
    final (today: _, :due, :fresh, :resting) =
        await ref.read(wordsByNeedProvider.future);
    return [
      for (final word in [...due, ...fresh, ...resting])
        if (word.lessonPhotoIds.isNotEmpty)
          (word: word.word, photoNoteIds: word.lessonPhotoIds),
    ];
  } catch (error) {
    debugPrint('Older words unavailable: ${error.runtimeType}');
    return const [];
  } finally {
    waiting.close();
  }
}

Future<void> openTodayLesson(BuildContext context, WidgetRef ref) async {
  try {
    final overview = await ref.read(homeDailyLessonProvider.future);
    if (!context.mounted) return;
    final mission = ref.read(currentDailyMissionProvider);
    await _openNode(
      context,
      overview.todayNode,
      ref: ref,
      userId: mission?.userId,
      currentMission: mission,
      isToday: true,
    );
  } catch (error, stackTrace) {
    debugPrint('Unable to open today\'s lesson: $error');
    debugPrintStack(stackTrace: stackTrace);
    if (context.mounted) {
      _showMessage(context, tr('Chưa mở được bài hôm nay. Hãy thử lại sau.'));
    }
  }
}

void _openSameDayLibrary(BuildContext context, DailyLessonNode node) {
  context.push(
    Uri(
      path: '/storage',
      queryParameters: {
        'from': '${node.startsAt.millisecondsSinceEpoch}',
        'to': '${node.endsAt.millisecondsSinceEpoch}',
      },
    ).toString(),
  );
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String _actionLabel(DailyLessonNode node, LessonSession? session) {
  if (node.status == DailyLessonStatus.pendingSync) {
    return tr('Đang chờ đồng bộ');
  }
  if (node.status == DailyLessonStatus.syncFailed) {
    return tr('Thử đồng bộ lại');
  }
  if (session != null) {
    switch (session.status) {
      case LessonSessionStatus.active:
      case LessonSessionStatus.paused:
        return tr('Tiếp tục bài học {0}/{1}',
            [session.mastery.completedCount, session.mastery.totalCount]);
      case LessonSessionStatus.blocked:
        return tr('Xem bài học bị chặn');
      case LessonSessionStatus.completed:
        return node.status == DailyLessonStatus.completed
            ? tr('Chơi lại · thưởng 1/3')
            : tr('Xem kết quả 100%');
      case LessonSessionStatus.abandoned:
        return tr('Xem bài đã bỏ');
      case LessonSessionStatus.expired:
        return tr('Xem nhiệm vụ hết hạn');
    }
  }
  switch (node.status) {
    case DailyLessonStatus.noData:
      return tr('Chụp thêm ảnh');
    case DailyLessonStatus.ready:
      return tr('Bắt đầu bài học');
    case DailyLessonStatus.inProgress:
      return tr(
          'Tiếp tục bài học {0}/{1}', [node.correctWords, node.lessonWords]);
    case DailyLessonStatus.pendingSync:
      return tr('Đang chờ đồng bộ');
    case DailyLessonStatus.syncFailed:
      return tr('Thử đồng bộ lại');
    case DailyLessonStatus.completed:
    case DailyLessonStatus.expired:
      return tr('Chơi lại');
  }
}

_StatusPresentation _taskStatusPresentation(
  DailyLessonNode node,
  LessonSession? session,
) {
  if (session == null) return _statusPresentation(node.status);
  if (session.status == LessonSessionStatus.completed &&
      {
        DailyLessonStatus.pendingSync,
        DailyLessonStatus.syncFailed,
        DailyLessonStatus.completed,
      }.contains(node.status)) {
    return _statusPresentation(node.status);
  }
  return switch (session.status) {
    LessonSessionStatus.active ||
    LessonSessionStatus.paused =>
      _StatusPresentation(
        tr('Đang học'),
        AppColors.blue,
        Icons.play_circle_outline,
      ),
    LessonSessionStatus.blocked => _StatusPresentation(
        tr('Thiếu ảnh nguồn'),
        AppColors.yellow,
        Icons.broken_image_outlined,
      ),
    LessonSessionStatus.completed => _StatusPresentation(
        tr('Hoàn thành'),
        AppColors.mint,
        Icons.check_circle_outline,
      ),
    LessonSessionStatus.abandoned => _StatusPresentation(
        tr('Đã bỏ bài'),
        AppColors.yellow,
        Icons.flag_outlined,
      ),
    LessonSessionStatus.expired => _StatusPresentation(
        tr('Hết hạn'),
        AppColors.mutedInk,
        Icons.event_busy_outlined,
      ),
  };
}

_StatusPresentation _statusPresentation(DailyLessonStatus status) {
  switch (status) {
    case DailyLessonStatus.noData:
      return _StatusPresentation(
        tr('Chụp thêm ảnh để mở'),
        AppColors.yellow,
        Icons.add_a_photo_outlined,
      );
    case DailyLessonStatus.ready:
      return _StatusPresentation(
        tr('Sẵn sàng học'),
        AppColors.mint,
        Icons.play_arrow_rounded,
      );
    case DailyLessonStatus.inProgress:
      return _StatusPresentation(
        tr('Đang học'),
        AppColors.blue,
        Icons.school_outlined,
      );
    case DailyLessonStatus.pendingSync:
      return _StatusPresentation(
        tr('Chờ đồng bộ'),
        AppColors.yellow,
        Icons.cloud_upload_outlined,
      );
    case DailyLessonStatus.syncFailed:
      return _StatusPresentation(
        tr('Đồng bộ lỗi'),
        AppColors.coral,
        Icons.sync_problem_rounded,
      );
    case DailyLessonStatus.completed:
      return _StatusPresentation(
        tr('Đã hoàn thành'),
        AppColors.mint,
        Icons.check_circle_outline_rounded,
      );
    case DailyLessonStatus.expired:
      return _StatusPresentation(
        tr('Đã quá hạn'),
        AppColors.coral,
        Icons.history_rounded,
      );
  }
}

String _reasonLabel(DailyLessonExclusionReason reason) {
  switch (reason) {
    case DailyLessonExclusionReason.duplicate:
      return tr('Từ bị trùng');
    case DailyLessonExclusionReason.blurryImage:
      return tr('Ảnh mờ');
    case DailyLessonExclusionReason.notRecognized:
      return tr('Không nhận diện được');
    case DailyLessonExclusionReason.wrongLearningLanguage:
      return tr('Không đúng ngôn ngữ đang học');
    case DailyLessonExclusionReason.pendingProcessing:
      return tr('Ảnh vẫn đang xử lý');
  }
}

bool _sameDay(DateTime left, DateTime right) =>
    left.year == right.year &&
    left.month == right.month &&
    left.day == right.day;

Color _lightSurface(Color accent) => Color.alphaBlend(
      accent.withValues(alpha: 0.22),
      AppColors.softWhite,
    );

class _StatusPresentation {
  const _StatusPresentation(this.label, this.color, this.icon);

  final String label;
  final Color color;
  final IconData icon;
}
