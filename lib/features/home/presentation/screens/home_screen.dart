import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/support_card.dart';
import '../../../legal/legal_links.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/motion/ambient_motion.dart';
import '../../../../shared/motion/scroll_picture.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/gold_coin_icon.dart';
import '../../../../shared/navigation/bottom_nav_bar.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/scene_button.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../announcements/announcement_card.dart';
import '../../../first_steps/first_steps_card.dart';
import '../../../first_steps/first_steps_provider.dart';
import '../../../guide/guide_button.dart';
import '../../../guide/guide_pages.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../../quests/presentation/widgets/home_quest_strip.dart';
import '../../../scene_sound/scene_sound_button.dart';
import '../../../scene_sound/scene_sounds.dart';
import '../../../solo_arena/presentation/widgets/home_arena_card.dart';
import '../../../settings/presentation/providers/current_user_profile_provider.dart';
import '../providers/home_provider.dart';
import '../providers/streak_flame_provider.dart';
import '../../../mini_games/presentation/providers/lesson_session_provider.dart';
import '../widgets/home_fun_card.dart';
import '../widgets/lesson_map_winding_path.dart';
import '../../../../core/i18n/tr.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(homeProvider);
    final state = dashboard.asData?.value;
    // The wallet streams live; a balance the shop has not seen means the
    // account changed elsewhere, so its pet and map may have changed too.
    ref.listen(homeProvider.select((home) => home.asData?.value.yuzuBalance),
        (_, balance) {
      final shop = ref.read(shopProvider).valueOrNull;
      if (balance != null && shop != null && shop.balance != balance) {
        unawaited(ref.read(shopProvider.notifier).refresh());
      }
    });
    final flameAction = ref.watch(streakFlameProvider);
    final confirmedFlame = flameAction.valueOrNull;
    final streakDays = confirmedFlame != null &&
            confirmedFlame.ownerId == state?.userId &&
            !confirmedFlame.updatedAt.isBefore(state!.updatedAt)
        ? confirmedFlame.streakDays
        : state?.streakDays ?? 0;
    final flameLit = ref.watch(flameLitTodayProvider);
    final unread =
        ref.watch(homeUnreadNotificationsProvider).asData?.value ?? 0;
    final petLoadout = ref.watch(petLoadoutProvider);
    final localPendingYuzu = state == null
        ? 0
        : ref.watch(lessonPendingYuzuProvider(state.userId)).valueOrNull ?? 0;
    final pendingYuzu = state == null
        ? localPendingYuzu
        : (state.pendingYuzu > localPendingYuzu
            ? state.pendingYuzu
            : localPendingYuzu);

    final steps = ref.watch(firstStepsProvider).valueOrNull;
    // An empty album with a streak is a returning person on a new device.
    final guide = steps != null &&
            !steps.isDone &&
            (steps.isNewAccount || state?.streakDays == 0)
        ? steps
        : null;
    final startsSmall = guide?.isNewAccount ?? false;

    return GraphPaperScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          key: const Key('home-scroll-view'),
          // GraphPaperScaffold overlays the navigation on the scroll viewport.
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            BottomNavBar.contentHeight + 32,
          ),
          child: Center(
            child: SizedBox(
              width: SideNavScope.of(context) ? null : 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'HomeScreen',
                    style: TextStyle(fontSize: 0, color: Colors.transparent),
                  ),
                  _HomeTopBar(
                    unreadNotifications: unread,
                  ),
                  const SizedBox(height: 12),
                  const HomeAnnouncement(),
                  if (guide != null) ...[
                    FirstStepsCard(steps: guide),
                    const SizedBox(height: 16),
                  ],
                  ScrollPicture(
                      child: _HomeWelcomeCard(
                    displayName: state?.displayName,
                    avatarUrl: ref
                        .watch(currentUserProfileProvider)
                        .valueOrNull
                        ?.avatarUrl,
                    balance: state?.yuzuBalance,
                    pendingYuzu: pendingYuzu,
                    streakDays: streakDays,
                    petLoadout: petLoadout,
                    flameLit: flameLit,
                    onLightFlame: state == null || flameAction.isLoading
                        ? null
                        : () => _lightFlame(context, ref),
                  )),
                  if (state?.isOffline == true) ...[
                    const SizedBox(height: 14),
                    _OfflineNotice(updatedAt: state!.updatedAt),
                  ],
                  if (dashboard.hasError && state == null) ...[
                    const SizedBox(height: 14),
                    _HomeLoadError(
                      onRetry: () => ref.invalidate(homeProvider),
                    ),
                  ],
                  if (dashboard.isLoading && state == null) ...[
                    const SizedBox(height: 28),
                    const Center(
                      child: CircularProgressIndicator(
                        key: Key('home-loading'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const HomeDailyTask(),
                  if (!startsSmall) ...const [
                    SizedBox(height: 20),
                    ScrollPicture(child: LessonMapWindingPath()),
                    SizedBox(height: 20),
                    ScrollPicture(child: HomeFunCard()),
                    SizedBox(height: 20),
                    ScrollPicture(child: HomeArenaCard()),
                    SizedBox(height: 20),
                    SupportCard(),
                  ],
                  const SizedBox(height: 20),
                  const LegalLinks(),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BottomNavBar(),
    );
  }
}

Future<void> _lightFlame(BuildContext context, WidgetRef ref) async {
  try {
    final result = await ref.read(streakFlameProvider.notifier).light();
    if (!context.mounted || result == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.incremented
          ? tr('Đã thắp lửa! Chuỗi học: {0} ngày.', [result.streakDays])
          : tr('Hôm nay bạn đã thắp lửa hoặc hoàn thành bài học rồi.')),
    ));
  } catch (error) {
    if (!context.mounted) return;
    final missingBackend =
        error is PostgrestException && error.code == 'PGRST202';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(missingBackend
          ? tr(
              'Tính năng thắp lửa chưa được cập nhật trên máy chủ. Vui lòng thử lại sau.')
          : tr('Chưa thắp lửa được. Kiểm tra kết nối và thử lại.')),
    ));
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({
    required this.unreadNotifications,
  });

  final int unreadNotifications;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            tr('Trang chủ'),
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const GuideButton(GuidePage.home),
        // The side menu already has both.
        if (!SideNavScope.of(context)) ...[
          const SizedBox(width: 8),
          _NotificationButton(unread: unreadNotifications),
          const SizedBox(width: 8),
          SizedBox.square(
            dimension: 48,
            child: StickerButton(
              key: const Key('home-settings-button'),
              onPressed: () => context.push('/settings'),
              semanticLabel: tr('Cài đặt'),
              icon: const Icon(Icons.settings_rounded, size: 24),
              radius: 14,
              padding: EdgeInsets.zero,
              expand: true,
            ),
          ),
        ],
      ],
    );
  }
}

class _HomeWelcomeCard extends StatelessWidget {
  const _HomeWelcomeCard({
    required this.displayName,
    required this.avatarUrl,
    required this.balance,
    required this.pendingYuzu,
    required this.streakDays,
    required this.flameLit,
    required this.onLightFlame,
    required this.petLoadout,
  });

  final String? displayName;
  final String? avatarUrl;
  final int? balance;
  final int pendingYuzu;
  final int streakDays;
  final bool flameLit;
  final VoidCallback? onLightFlame;
  final Map<String, String> petLoadout;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-welcome-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(3, 3)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420;
          final roomy = constraints.maxWidth >= 900;
          final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.25;
          final balanceBadge = _CoinBalanceBadge(
            balance: balance,
            pendingYuzu: pendingYuzu,
            compact: compact,
          );
          final streakBadge = Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.ink, offset: Offset(0, 3)),
              ],
            ),
            child: Row(
              children: [
                _BobbingFlameIcon(
                  key: const Key('home-streak-flame'),
                  size: compact ? 30 : 36,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    label: tr('Chuỗi {0} ngày{1}', [
                      streakDays,
                      pendingYuzu > 0 ? tr(', đang chờ đồng bộ') : ''
                    ]),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: '$streakDays ',
                          style: const TextStyle(
                            color: Color(0xFFB42318),
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        TextSpan(
                          text: tr('ngày học liên tục'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ]),
                      key: const Key('home-streak-summary'),
                    ),
                  ),
                ),
              ],
            ),
          );
          final button = _LightTheFlameButton(
            width: largeText ? constraints.maxWidth : constraints.maxWidth * .4,
            compact: compact,
            lit: flameLit,
            onPressed: onLightFlame,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Tooltip(
                    message: tr('Đổi ảnh đại diện'),
                    child: InkWell(
                      key: const Key('home-change-avatar'),
                      customBorder: const CircleBorder(),
                      onTap: () => context.push('/avatar'),
                      child: AppUserAvatar(
                        key: const Key('home-welcome-avatar'),
                        avatarUrl: avatarUrl,
                        size: compact
                            ? 48
                            : roomy
                                ? 104
                                : 80,
                        backgroundColor: AppColors.paleGold,
                        borderWidth: 2.5,
                      ),
                    ),
                  ),
                  SizedBox(width: compact ? 10 : 14),
                  Expanded(
                    child: _HomeGreeting(
                      displayName: displayName,
                      compact: compact,
                      roomy: roomy,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: compact || largeText
                        ? constraints.maxWidth * .43
                        : null,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: balanceBadge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _HomePet(loadout: petLoadout),
              const HomeQuestStrip(),
              const SizedBox(height: 16),
              if (largeText) ...[
                streakBadge,
                const SizedBox(height: 12),
                button,
              ] else
                Row(
                  children: [
                    Expanded(child: streakBadge),
                    const SizedBox(width: 10),
                    button,
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HomePet extends StatelessWidget {
  const _HomePet({required this.loadout});

  final Map<String, String> loadout;

  /// The rest of the card and the chat button below it.
  static const _roomBelow = 496.0;

  /// The stage grows with the window, but the buttons under it stay in view.
  static double _height(BuildContext context, double width) =>
      (width * .42).clamp(
        170,
        SideNavScope.of(context)
            ? (MediaQuery.sizeOf(context).height - _roomBelow).clamp(270, 480)
            : 270,
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Container(
          key: const Key('home-pet'),
          height: _height(context, box.maxWidth),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.ink, width: 2),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PetStage(loadout: loadout),
              // Practice matches work without friends, so the arena must be
              // reachable even where the Friends tab is not available.
              Positioned(
                left: 10,
                top: 10,
                child: SceneButton(
                  key: const Key('home-pet-arena'),
                  label: tr('Đấu trường'),
                  icon: Icons.sports_esports_rounded,
                  onPressed: () => context.push('/solo-arena'),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 14,
                child: SceneSoundButton(
                  key: const Key('home-pet-sound'),
                  kind: SceneSoundChoice.background,
                  sceneryId: loadout['background'],
                ),
              ),
              Positioned(
                right: 12,
                bottom: 14,
                child: SceneButton(
                  key: const Key('home-pet-wardrobe'),
                  label: tr('Thay đồ'),
                  icon: Icons.checkroom_rounded,
                  onPressed: () => context.go('/pet-shop'),
                ),
              ),
            ],
          ),
        ),
      );
}

class _HomeGreeting extends StatelessWidget {
  const _HomeGreeting({
    required this.displayName,
    required this.compact,
    required this.roomy,
  });

  final String? displayName;
  final bool compact;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            tr('Chào {0}!', [
              displayName?.trim().isNotEmpty == true ? displayName : tr('bạn')
            ]),
            key: const Key('home-greeting'),
            maxLines: compact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.ink,
              fontFamily: 'Nunito',
              fontSize: compact
                  ? 17
                  : roomy
                      ? 30
                      : 22,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 4),
          ExcludeSemantics(
            child: Icon(
              Icons.waving_hand_rounded,
              color: AppColors.orangeText,
              size: compact
                  ? 20
                  : roomy
                      ? 34
                      : 25,
            ),
          ),
        ],
      ],
    );
  }
}

class _CoinBalanceBadge extends StatelessWidget {
  const _CoinBalanceBadge({
    required this.balance,
    required this.pendingYuzu,
    this.compact = false,
  });

  final int? balance;
  final int pendingYuzu;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-coin-balance'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 14,
        vertical: compact ? 8 : 9,
      ),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        border: Border.all(color: AppColors.ink, width: 1.5),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoldCoinIcon(size: compact ? 16 : 24),
          SizedBox(width: compact ? 5 : 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                balance == null
                    ? tr('— xu vàng')
                    : tr('{0} xu vàng', [balance]),
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: compact ? 12 : 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (pendingYuzu > 0)
                Text(
                  tr('{0} xu vàng đang chờ đồng bộ', [pendingYuzu]),
                  key: const Key('home-pending-yuzu'),
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, size: 24),
          ],
        ],
      ),
    );
  }
}

class _LightTheFlameButton extends StatelessWidget {
  const _LightTheFlameButton({
    required this.width,
    required this.compact,
    required this.lit,
    required this.onPressed,
  });

  final double width;
  final bool compact;

  /// Today is already in the streak: grey until the next day.
  final bool lit;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const litPadding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    final done = tr('Đã thắp hôm nay');
    return SizedBox(
      key: const Key('home-light-the-flame-button'),
      width: width,
      height: compact ? 48 : 58,
      child: lit
          ? StickerButton(
              semanticLabel: done,
              surfaceColor: const Color(0xFFDEDBD3),
              borderColor: const Color(0xFF8A857B),
              edgeColor: const Color(0xFFBDB8AD),
              showShadow: false,
              padding: litPadding,
              radius: 999,
              expand: true,
              // Not a label: those stay on one line, too long for a phone.
              icon: SizedBox(
                width: math.max(0, width - litPadding.horizontal),
                child: Text(
                  // On a phone it breaks as "Đã thắp / hôm nay", never
                  // before the last word.
                  done.replaceFirst(RegExp(r' (?=\S+$)'), '\u00a0'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    color: const Color(0xFF4A4A4A),
                    fontSize: compact ? 13 : 16,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
          : StickerButton(
              label: tr('Thắp lửa'),
              onPressed: onPressed,
              surfaceColor: AppColors.duoGreen,
              borderColor: AppColors.ink,
              edgeColor: const Color(0xFF46A302),
              showShadow: true,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              fontSize: compact ? 14 : 16,
              radius: 999,
              expand: true,
            ),
    );
  }
}

class _BobbingFlameIcon extends StatefulWidget {
  const _BobbingFlameIcon({
    super.key,
    required this.size,
  });

  final double size;

  @override
  State<_BobbingFlameIcon> createState() => _BobbingFlameIconState();
}

class _BobbingFlameIconState extends State<_BobbingFlameIcon>
    with AmbientMotion {
  static const _secondsUpAndDown = 1.7;
  final _bob = ValueNotifier<double>(0);

  @override
  void onAmbientTick(double seconds) =>
      _bob.value = (_bob.value + seconds / _secondsUpAndDown) % 1;

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('Lửa chuỗi học'),
      child: RepaintBoundary(
        child: ValueListenableBuilder(
          valueListenable: _bob,
          child: Image.asset(
            'assets/images/fluent_fire_3d.png',
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          builder: (context, bob, child) => Transform.translate(
            offset: Offset(0, 1.5 * math.cos(bob * 2 * math.pi)),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({required this.unread});

  final int unread;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox.square(
          dimension: 48,
          child: StickerButton(
            key: const Key('home-notification-button'),
            onPressed: () => context.push('/notifications'),
            semanticLabel: unread == 0
                ? tr('Thông báo, không có thông báo chưa đọc')
                : tr('Thông báo, {0} thông báo chưa đọc', [unread]),
            icon: const Icon(Icons.notifications_none_rounded, size: 24),
            surfaceColor: AppColors.softWhite,
            radius: 14,
            padding: EdgeInsets.zero,
            expand: true,
          ),
        ),
        if (unread > 0)
          Positioned(
            right: -4,
            top: -5,
            child: Container(
              key: const Key('home-unread-badge'),
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: AppColors.coral,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.ink, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice({required this.updatedAt});

  final DateTime updatedAt;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-offline-notice'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blue.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Text(
        tr('Đang offline · dữ liệu Home cập nhật lần cuối {0}',
            [_formatTime(updatedAt)]),
        style: const TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _HomeLoadError extends StatelessWidget {
  const _HomeLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-load-error'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tr('Chưa tải được dữ liệu Home.'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(tr('Thử lại'))),
        ],
      ),
    );
  }
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(local.day)}/${twoDigits(local.month)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}
