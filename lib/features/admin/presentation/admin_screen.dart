import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../shared/widgets/app_user_avatar.dart';
import '../data/admin_data.dart';
import 'pages/announcements_page.dart';
import 'pages/numbers_pages.dart';
import 'pages/online_page.dart';
import 'pages/tech_pages.dart';
import 'pages/users_page.dart';
import 'pages/work_pages.dart';
import 'widgets/admin_ui.dart';

/// One page of the console. [hasPeriod] pages follow the 7, 30 or 90 days
/// chosen at the top.
enum AdminTab {
  overview(Icons.space_dashboard_rounded, hasPeriod: true),
  online(Icons.sensors_rounded),
  users(Icons.group_rounded),
  scans(Icons.photo_camera_rounded, hasPeriod: true),
  economy(Icons.savings_rounded, hasPeriod: true),
  learning(Icons.school_rounded, hasPeriod: true),
  feedback(Icons.forum_rounded),
  reports(Icons.flag_rounded),
  announcements(Icons.campaign_rounded),
  gifts(Icons.card_giftcard_rounded),
  app(Icons.phone_iphone_rounded, hasPeriod: true),
  system(Icons.dns_rounded),
  history(Icons.history_rounded);

  const AdminTab(this.icon, {this.hasPeriod = false});

  final IconData icon;
  final bool hasPeriod;

  String get label => switch (this) {
        overview => tr('Tổng quan'),
        online => tr('Đang hoạt động'),
        users => tr('Người dùng'),
        scans => tr('Quét ảnh AI'),
        economy => tr('Xu và cửa hàng'),
        learning => tr('Học tập và quay lại'),
        feedback => tr('Góp ý và báo lỗi'),
        reports => tr('Nội dung bị báo cáo'),
        announcements => tr('Tin gửi mọi người'),
        gifts => tr('Mã quà'),
        app => tr('Ứng dụng và lỗi'),
        system => tr('Máy chủ'),
        history => tr('Nhật ký'),
      };
}

const _groups = [
  [
    AdminTab.overview,
    AdminTab.online,
    AdminTab.users,
    AdminTab.scans,
    AdminTab.economy,
    AdminTab.learning,
  ],
  [
    AdminTab.feedback,
    AdminTab.reports,
    AdminTab.announcements,
    AdminTab.gifts,
  ],
  [AdminTab.app, AdminTab.system, AdminTab.history],
];

final adminDaysProvider = StateProvider<int>((ref) => 30);

/// The publisher's console. The server refuses every other account; this
/// screen only explains it.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key, required this.tab});

  final AdminTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(isAdminProvider);
    if (access.valueOrNull != true) {
      return Scaffold(
        backgroundColor: AdminColors.canvas,
        body: Center(
          child: access.isLoading
              ? const CircularProgressIndicator()
              : access.hasError
                  ? AdminMessage(
                      adminErrorMessage(access.error!),
                      icon: Icons.cloud_off_rounded,
                      action: AdminButton(
                        label: tr('Thử lại'),
                        onPressed: () => ref.invalidate(isAdminProvider),
                      ),
                    )
                  : AdminMessage(
                      tr('Trang này chỉ dành cho quản trị viên.'),
                      icon: Icons.lock_rounded,
                      action: AdminButton(
                        label: tr('Về Trang chủ'),
                        onPressed: () => context.go('/home'),
                      ),
                    ),
        ),
      );
    }

    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return Scaffold(
      backgroundColor: AdminColors.canvas,
      drawer: wide
          ? null
          : Drawer(
              backgroundColor: AdminColors.rail,
              width: 270,
              child: _Rail(tab: tab, inDrawer: true),
            ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) SizedBox(width: 244, child: _Rail(tab: tab)),
          Expanded(
            child: SafeArea(
              left: !wide,
              child: Column(
                children: [
                  _TopBar(tab: tab, wide: wide),
                  const Divider(height: 1, color: AdminColors.line),
                  Expanded(
                    child: SingleChildScrollView(
                      // Each page starts at its top.
                      key: ValueKey(tab),
                      padding: EdgeInsets.all(wide ? 24 : 14),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1280),
                          child: _page(context, ref),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context, WidgetRef ref) {
    final days = ref.watch(adminDaysProvider);
    void openUser(String id) => showDialog<void>(
          context: context,
          builder: (_) => UserDetailDialog(userId: id),
        );
    return switch (tab) {
      AdminTab.overview => OverviewPage(days: days),
      AdminTab.online => OnlinePage(openUser: openUser),
      AdminTab.users => UsersPage(openUser: openUser),
      AdminTab.scans => ScansPage(days: days),
      AdminTab.economy => EconomyPage(days: days, openUser: openUser),
      AdminTab.learning => LearningPage(days: days),
      AdminTab.feedback => FeedbackPage(openUser: openUser),
      AdminTab.reports => ReportsPage(openUser: openUser),
      AdminTab.announcements => const AnnouncementsPage(),
      AdminTab.gifts => const GiftCodesPage(),
      AdminTab.app => AppHealthPage(days: days),
      AdminTab.system => const SystemPage(),
      AdminTab.history => const HistoryPage(),
    };
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.tab, required this.wide});

  final AdminTab tab;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = AdminChoice(
      values: {
        for (final days in [7, 30, 90]) days: tr('{0} ngày', [days]),
      },
      selected: ref.watch(adminDaysProvider),
      onChanged: (days) => ref.read(adminDaysProvider.notifier).state = days,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 6, 10, wide ? 18 : 6, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!wide)
                IconButton(
                  tooltip: tr('Mở danh mục'),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: wide ? 24 : 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (tab.hasPeriod && wide) period,
              IconButton(
                key: const Key('admin-refresh'),
                tooltip: tr('Tải số liệu mới'),
                onPressed: () => ref.invalidate(adminDataProvider),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (tab.hasPeriod && !wide)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: period,
            ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.tab, this.inDrawer = false});

  final AdminTab tab;
  final bool inDrawer;

  @override
  Widget build(BuildContext context) {
    final names = [tr('Số liệu'), tr('Việc cần làm'), tr('Kỹ thuật')];
    return Material(
      color: AdminColors.rail,
      child: SafeArea(
        right: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          children: [
            Row(
              children: [
                const SizedBox(width: 6),
                const AppUserAvatar(
                  avatarUrl: null,
                  size: 36,
                  borderWidth: 0,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Deery Vocab',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        tr('Quản trị'),
                        style: AdminText.muted
                            .copyWith(color: const Color(0xFFC9BFB0)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            for (final (index, group) in _groups.indexed) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 6),
                child: Text(
                  names[index],
                  style:
                      AdminText.muted.copyWith(color: const Color(0xFFC9BFB0)),
                ),
              ),
              for (final item in group)
                _RailItem(
                  key: Key('admin-tab-${item.name}'),
                  icon: item.icon,
                  label: item.label,
                  isSelected: item == tab,
                  onTap: () {
                    if (inDrawer) Navigator.of(context).pop();
                    if (item != tab) context.go('/admin/${item.name}');
                  },
                ),
            ],
            const SizedBox(height: 20),
            _RailItem(
              icon: Icons.arrow_back_rounded,
              label: tr('Về ứng dụng'),
              isSelected: false,
              onTap: () => context.go('/home'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.ink : const Color(0xFFF3ECE1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: isSelected,
        button: true,
        child: Material(
          color: isSelected ? AppColors.yellow : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: Colors.white.withValues(alpha: .08),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: AdminText.body.copyWith(
                        color: color,
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
