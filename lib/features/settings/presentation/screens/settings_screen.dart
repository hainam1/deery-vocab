// UC-SETT-01: profile, theme, PRO paywall, đăng xuất
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_version.dart';
import '../../../../core/i18n/app_language_provider.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/app_language_picker.dart';
import '../../../../shared/widgets/ink_select.dart';
import '../../../../core/entitlements/entitlement_provider.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/copy_username_button.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../onboarding/domain/entities/language_country_option.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../../language_profile/presentation/language_profile_provider.dart';
import '../../../onboarding/application/onboarding_status_store.dart';
import '../../../onboarding/presentation/providers/onboarding_status_provider.dart';
import '../../../library/presentation/providers/library_sync_provider.dart';
import '../../../admin/data/admin_data.dart';
import '../providers/cloud_backup_consent_provider.dart';
import '../providers/current_user_profile_provider.dart';
import '../widgets/account_contact_section.dart';
import '../widgets/device_notification_tiles.dart';
import '../widgets/feedback_dialog.dart';
import '../../../safety/chat_safety.dart';
import '../../../support/support_card.dart';
import '../widgets/gift_code_dialog.dart';
import '../widgets/photo_storage_tile.dart';
import '../widgets/pro_plan_card.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/settings_toggle.dart';
import '../../../../core/i18n/tr.dart';

typedef ResetOnboarding = Future<void> Function();

final resetOnboardingProvider = Provider<ResetOnboarding>(
  (ref) => () async {
    final userId = SupabaseService.auth.currentUser?.id;
    await resetOnboardingAndUpdateCache(
      userId: userId,
      resetRemote: () => SupabaseService.client.rpc('reset_my_onboarding'),
      store: ref.read(onboardingStatusStoreProvider),
    );
  },
);

/// UI screen tương ứng UC-SETT-01: profile, theme, PRO paywall, đăng xuất
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isResettingOnboarding = false;
  bool _isLoggingOut = false;
  bool _isUpdatingCloudBackup = false;
  bool _isBackfillingCloudBackup = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(entitlementProvider.notifier).refreshQuietly();
    });
  }

  Future<void> _editLanguageProfile(LanguageProfile? profile) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _LanguageProfileDialog(initialProfile: profile),
    );
    if (saved == true && mounted) {
      showTopNotification(
        context,
        SnackBar(content: Text(tr('Đã cập nhật ngôn ngữ của bạn.'))),
      );
    }
  }

  Future<void> _openFeedback() async {
    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const FeedbackDialog(),
    );
    if (sent == true && mounted) {
      showTopNotification(
        context,
        SnackBar(
          content: Text(tr('Đã gửi tới nhà phát hành. Cảm ơn bạn nhiều nhé!')),
        ),
      );
    }
  }

  Future<void> _changeCloudBackupConsent(bool enabled) async {
    if (enabled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => SettingsDialog(
          title: tr('Bật đồng bộ ảnh?'),
          icon: Icons.cloud_upload_rounded,
          accentColor: AppColors.blue,
          content: Text(
            tr(photoSyncExplanation),
          ),
          actions: [
            SettingsDialogAction(
              actionKey: const Key('cloud-backup-cancel-button'),
              label: tr('Để sau'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              surfaceColor: AppColors.softWhite,
            ),
            SettingsDialogAction(
              actionKey: const Key('cloud-backup-confirm-button'),
              label: tr('Đồng ý và bật'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.cloud_done_rounded),
              surfaceColor: AppColors.blue,
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isUpdatingCloudBackup = true);
    try {
      await ref.read(setCloudBackupConsentProvider)(enabled);

      if (!mounted) return;
      showTopNotification(
        context,
        SnackBar(
          content: Text(
            enabled
                ? tr('Đã bật đồng bộ ảnh.')
                : tr(
                    'Đã tắt đồng bộ trên thiết bị này. Ảnh đã tải lên chưa bị xóa.'),
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to update cloud backup consent: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      showTopNotification(
        context,
        SnackBar(
          content: Text(tr('Chưa đổi được đồng bộ ảnh. Vui lòng thử lại.')),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingCloudBackup = false);
    }
  }

  Future<void> _backfillExistingPhotoNotes() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SettingsDialog(
        title: tr('Sao lưu các bài đã có?'),
        icon: Icons.cloud_sync_rounded,
        accentColor: AppColors.mint,
        content: Text(
          tr('Chỉ các bài đang còn trong Thư viện, có đủ ảnh trên máy hoặc dùng ảnh đã nằm trên cloud mới được xếp để sao lưu. Ảnh bị thiếu và bài trong thùng rác sẽ được bỏ qua. Dữ liệu này không được dùng để train AI.'),
        ),
        actions: [
          SettingsDialogAction(
            actionKey: const Key('cloud-backup-backfill-cancel-button'),
            label: tr('Hủy'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            surfaceColor: AppColors.softWhite,
          ),
          SettingsDialogAction(
            actionKey: const Key('cloud-backup-backfill-confirm-button'),
            label: tr('Xác nhận sao lưu'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.backup_rounded),
            surfaceColor: AppColors.mint,
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBackfillingCloudBackup = true);
    try {
      final result = await ref.read(backfillExistingPhotoNotesProvider)();
      if (!mounted) return;
      final message = switch (result) {
        (:final queuedCount, :final missingMediaCount)
            when queuedCount > 0 && missingMediaCount > 0 =>
          tr('Đã xếp {0} bài cũ để sao lưu; bỏ qua {1} bài thiếu ảnh.',
              [queuedCount, missingMediaCount]),
        (:final queuedCount, missingMediaCount: _) when queuedCount > 0 =>
          tr('Đã xếp {0} bài cũ để sao lưu.', [queuedCount]),
        (queuedCount: _, :final missingMediaCount) when missingMediaCount > 0 =>
          tr('Không có bài đủ điều kiện; {0} bài đang thiếu ảnh.',
              [missingMediaCount]),
        _ => tr('Không có bài cũ nào cần sao lưu.'),
      };
      showTopNotification(
        context,
        SnackBar(content: Text(message)),
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to backfill cloud backup: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      showTopNotification(
        context,
        SnackBar(
          content:
              Text(tr('Không thể xếp bài cũ để sao lưu. Vui lòng thử lại.')),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBackfillingCloudBackup = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SettingsDialog(
        title: tr('Đăng xuất'),
        icon: Icons.logout_rounded,
        accentColor: AppColors.coral,
        content: Text(
          tr('Bạn có chắc chắn muốn đăng xuất khỏi Deery Vocab?'),
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 15,
          ),
        ),
        actions: [
          SettingsDialogAction(
            label: tr('Hủy'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            surfaceColor: AppColors.softWhite,
          ),
          SettingsDialogAction(
            actionKey: const Key('logout-confirm-button'),
            label: tr('Đăng xuất'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.logout_rounded),
            surfaceColor: AppColors.coral,
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    try {
      await ref.read(authProvider.notifier).signOut();

      if (!mounted) return;

      final authState = ref.read(authProvider);
      if (authState.hasError) {
        throw authState.error!;
      }

      context.go('/auth');
    } catch (error, stackTrace) {
      debugPrint('Failed to sign out: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      showTopNotification(
        context,
        SnackBar(
          content: Text(tr('Không thể đăng xuất. Vui lòng thử lại.')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _resetOnboarding() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SettingsDialog(
        title: 'Reset onboarding',
        icon: Icons.restart_alt_rounded,
        accentColor: AppColors.coral,
        content: Text(tr('Bạn chắc chắn muốn reset onboarding?')),
        actions: [
          SettingsDialogAction(
            label: tr('Hủy'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            surfaceColor: AppColors.softWhite,
          ),
          SettingsDialogAction(
            label: tr('Reset'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.restart_alt_rounded),
            surfaceColor: AppColors.coral,
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isResettingOnboarding = true);

    try {
      await ref.read(resetOnboardingProvider)();
      await ref.read(authProvider.notifier).signOut();

      if (!mounted) return;

      final authState = ref.read(authProvider);
      if (authState.hasError) {
        throw authState.error!;
      }

      context.go('/auth');
    } catch (error, stackTrace) {
      debugPrint('Failed to reset onboarding: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      showTopNotification(
        context,
        SnackBar(
          content: Text(tr('Không thể reset onboarding. Vui lòng thử lại.')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isResettingOnboarding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entitlements = ref.watch(entitlementProvider);
    final user = SupabaseService.auth.currentUser;
    final databaseProfile = ref.watch(currentUserProfileProvider).valueOrNull;
    final languageUserId = ref.watch(currentLanguageProfileUserIdProvider);
    final languageState = ref.watch(languageProfileProvider);
    final languageProfile = languageState.profile;
    final libraryUserId = ref.watch(currentLibraryUserIdProvider);
    final cloudBackupConsent = ref.watch(cloudBackupConsentProvider);
    const cloudBackupAvailable = librarySyncEnabled;
    final cloudBackupEnabled = cloudBackupConsent.maybeWhen(
      data: (account) => account?.cloudBackupEnabled ?? false,
      orElse: () => false,
    );
    final cloudBackupLoading = cloudBackupConsent.isLoading;
    final cloudBackupError = cloudBackupConsent.hasError;
    final metadata = user?.userMetadata;
    final accountEmail = user?.email ?? '';
    final hasEmail = accountEmail.isNotEmpty;
    final databaseDisplayName = databaseProfile?.displayName.trim() ?? '';
    final metadataDisplayName =
        (metadata?['display_name'] as String?)?.trim() ?? '';
    final displayName = databaseDisplayName.isNotEmpty
        ? databaseDisplayName
        : metadataDisplayName.isNotEmpty
            ? metadataDisplayName
            : hasEmail
                ? accountEmail.split('@').first
                : tr('Học viên');
    final username = databaseProfile?.username ?? '';
    final email = hasEmail ? accountEmail : tr('Chưa liên kết email');

    return GraphPaperScaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Test finder compatibility label
            const Text(
              'SettingsScreen',
              style: TextStyle(fontSize: 0, color: Colors.transparent),
            ),

            // Top Header Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  // Back Button
                  const AppBackButton(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      tr('Cài đặt'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Settings Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  // Profile Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.ink,
                        width: 2.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ink,
                          offset: Offset(4, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Avatar
                        Tooltip(
                          message: tr('Đổi ảnh đại diện'),
                          child: InkWell(
                            key: const Key('settings-change-avatar'),
                            customBorder: const CircleBorder(),
                            onTap: () => context.push('/avatar'),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AppUserAvatar(
                                  key: const Key('settings-user-avatar'),
                                  avatarUrl: databaseProfile?.avatarUrl,
                                  size: 72,
                                  backgroundColor: AppColors.yellow,
                                  borderWidth: 2.2,
                                ),
                                Positioned(
                                  right: -4,
                                  bottom: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: AppColors.yellow,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: AppColors.ink, width: 2),
                                    ),
                                    child: const Icon(
                                      Icons.edit_rounded,
                                      size: 14,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.ink,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (entitlements.can(
                                    AppCapability.aiScanAdvanced,
                                  )) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      key: const Key('pro-badge'),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.yellow,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppColors.ink,
                                          width: 1.6,
                                        ),
                                      ),
                                      child: const Text(
                                        'PRO',
                                        style: TextStyle(
                                          color: AppColors.ink,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (username.isNotEmpty)
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Username: @$username',
                                        key: const Key('settings-username'),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: AppColors.ink,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    CopyUsernameButton(
                                      key: const Key('settings-copy-username'),
                                      username: username,
                                    ),
                                  ],
                                )
                              else
                                const SizedBox(height: 4),
                              Text(
                                email,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.mutedInk,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (user != null) ...[
                    _buildSectionHeading(
                      title: tr('Tài khoản'),
                      accent: AppColors.coral,
                    ),
                    const SizedBox(height: 8),
                    const AccountContactSection(),
                    const SizedBox(height: 16),
                  ],

                  if (!entitlements.isLoading) ...[
                    if (entitlements.isPro)
                      ProActiveCard(until: entitlements.subscriptionEndDate!)
                    else
                      const ProPlanCard(),
                    const SizedBox(height: 16),
                  ],

                  // General Settings Section
                  _buildSectionHeading(
                    title: tr('Ứng dụng'),
                    accent: AppColors.blue,
                  ),
                  const SizedBox(height: 8),

                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.ink,
                        width: 2.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ink,
                          offset: Offset(4, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildSettingTile(
                          icon: Icons.translate_rounded,
                          iconColor: AppColors.yellow,
                          title: tr('Ngôn ngữ giao diện'),
                          subtitle: ref.watch(appLanguageProvider).nativeName,
                          onTap: () => showAppLanguagePicker(context),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                        const Divider(
                          height: 1,
                          indent: 56,
                          color: Color(0x241A1A1A),
                        ),
                        _buildSettingTile(
                          icon: Icons.language_rounded,
                          iconColor: AppColors.blue,
                          title: tr('Ngôn ngữ giao tiếp và học'),
                          subtitle: languageProfile == null
                              ? languageUserId == null
                                  ? tr('Đăng nhập để thiết lập')
                                  : tr('Chưa thiết lập')
                              : tr('Giao tiếp: {0} · Muốn học: {1}\n{2}', [
                                  languageLabel(
                                      languageProfile.nativeLanguageCode),
                                  languageLabel(
                                      languageProfile.learningLanguageCode),
                                  proficiencyLabel(
                                      languageProfile.proficiencyLevel)
                                ]),
                          onTap:
                              languageUserId == null || languageState.isSaving
                                  ? null
                                  : () => _editLanguageProfile(languageProfile),
                          trailing: languageState.isRefreshing
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.chevron_right_rounded),
                        ),
                        const Divider(
                          height: 1,
                          indent: 56,
                          color: Color(0x241A1A1A),
                        ),
                        DeviceNotificationTiles(iconBadge: _buildIconBadge),
                        if (languageUserId != null)
                          ChatSafetySettings(iconBadge: _buildIconBadge),
                        _buildSettingTile(
                          icon: Icons.card_giftcard_rounded,
                          iconColor: AppColors.pink,
                          title: tr('Nhập mã quà'),
                          subtitle: languageUserId == null
                              ? tr('Đăng nhập để nhận quà')
                              : tr('Nhận xu hoặc Deery Pro từ mã của bạn'),
                          onTap: languageUserId == null
                              ? null
                              : () => openGiftCode(context, ref),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                        const Divider(
                          height: 1,
                          indent: 56,
                          color: Color(0x241A1A1A),
                        ),
                        _buildSettingTile(
                          icon: Icons.mail_rounded,
                          iconColor: AppColors.coral,
                          title: tr('Góp ý và báo lỗi'),
                          subtitle: languageUserId == null
                              ? tr('Đăng nhập để gửi cho nhà phát hành')
                              : tr('Gửi thẳng tới nhà phát hành'),
                          onTap: languageUserId == null ? null : _openFeedback,
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                        const Divider(
                          height: 1,
                          indent: 56,
                          color: Color(0x241A1A1A),
                        ),
                        if (ref.watch(isAdminProvider).valueOrNull ??
                            false) ...[
                          _buildSettingTile(
                            icon: Icons.space_dashboard_rounded,
                            iconColor: AppColors.yellow,
                            title: tr('Trang quản trị'),
                            subtitle: tr('Số liệu, người dùng, mã quà'),
                            onTap: () => context.go('/admin'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                          const Divider(
                            height: 1,
                            indent: 56,
                            color: Color(0x241A1A1A),
                          ),
                        ],
                        // Web only, like the card on the home page.
                        if (kIsWeb) ...[
                          _buildSettingTile(
                            icon: Icons.local_cafe_rounded,
                            iconColor: AppColors.yellow,
                            title: tr('Ủng hộ nhà phát triển'),
                            subtitle: tr(
                                'Mời mình một ly cà phê nếu bạn thấy app có ích.'),
                            onTap: () => showSupportDialog(context),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                          const Divider(
                            height: 1,
                            indent: 56,
                            color: Color(0x241A1A1A),
                          ),
                        ],
                        _buildSettingTile(
                          icon: Icons.info_outline_rounded,
                          iconColor: AppColors.lime,
                          title: tr('Phiên bản'),
                          subtitle: appVersion,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  _buildSectionHeading(
                    title: tr('Dữ liệu và quyền riêng tư'),
                    accent: AppColors.mint,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.ink,
                        width: 2.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ink,
                          offset: Offset(4, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: const BorderSide(
                          color: Colors.transparent,
                          width: 0,
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.blue.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.ink,
                                      width: 1.8,
                                    ),
                                  ),
                                  child: _isUpdatingCloudBackup
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.ink,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.cloud_upload_outlined,
                                          color: AppColors.ink,
                                          size: 22,
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('Đồng bộ ảnh'),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        !cloudBackupAvailable
                                            ? tr(
                                                'Bản này chỉ lưu ảnh trên thiết bị')
                                            : libraryUserId == null
                                                ? tr('Đăng nhập để đồng bộ ảnh')
                                                : cloudBackupError
                                                    ? tr(
                                                        'Không đọc được trạng thái trên máy')
                                                    : cloudBackupEnabled
                                                        ? tr(
                                                            'Ảnh hiện trên mọi thiết bị bạn đăng nhập')
                                                        : tr(
                                                            'Ảnh chỉ lưu trên thiết bị này'),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.mutedInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SettingsToggle(
                                  key: const Key('cloud-backup-switch'),
                                  value: cloudBackupEnabled,
                                  semanticLabel: tr('Đồng bộ ảnh'),
                                  onChanged: !cloudBackupAvailable ||
                                          libraryUserId == null ||
                                          cloudBackupLoading ||
                                          _isUpdatingCloudBackup ||
                                          _isBackfillingCloudBackup
                                      ? null
                                      : _changeCloudBackupConsent,
                                ),
                              ],
                            ),
                          ),
                          if (cloudBackupAvailable && cloudBackupEnabled)
                            ListTile(
                              key: const Key('cloud-backup-backfill-button'),
                              enabled: !_isUpdatingCloudBackup &&
                                  !_isBackfillingCloudBackup,
                              leading: _buildIconBadge(
                                icon: Icons.cloud_sync_outlined,
                                color: AppColors.mint,
                              ),
                              contentPadding: const EdgeInsets.fromLTRB(
                                16,
                                8,
                                12,
                                10,
                              ),
                              title: Text(
                                tr('Đồng bộ lại ảnh cũ'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.ink,
                                ),
                              ),
                              subtitle: Text(
                                tr('Dùng khi thiết bị khác còn thiếu ảnh'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                              trailing: _isBackfillingCloudBackup
                                  ? const SizedBox.square(
                                      dimension: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: AppColors.ink,
                                    ),
                              onTap: _isBackfillingCloudBackup
                                  ? null
                                  : _backfillExistingPhotoNotes,
                            ),
                          if (libraryUserId != null)
                            PhotoStorageTile(
                              syncEnabled:
                                  cloudBackupAvailable && cloudBackupEnabled,
                              leading: _buildIconBadge(
                                icon: Icons.sd_storage_outlined,
                                color: AppColors.yellow,
                              ),
                            ),
                          if (cloudBackupError)
                            Align(
                              alignment: Alignment.centerRight,
                              child: StickerButton(
                                key: const Key('cloud-backup-retry-button'),
                                onPressed: () =>
                                    ref.invalidate(cloudBackupConsentProvider),
                                icon: const Icon(Icons.refresh_rounded),
                                text: tr('Thử lại'),
                                semanticLabel: tr('Thử lại trạng thái sao lưu'),
                                surfaceColor: AppColors.yellow,
                                borderColor: AppColors.ink,
                                radius: 12,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Logout Button
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.ink,
                        width: 2.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ink,
                          offset: Offset(4, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('logout-button'),
                        borderRadius: BorderRadius.circular(22),
                        onTap: _isLoggingOut ? null : _signOut,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.coral.withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.ink,
                                    width: 1.8,
                                  ),
                                ),
                                child: _isLoggingOut
                                    ? const Padding(
                                        padding: EdgeInsets.all(10),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.ink,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.logout_rounded,
                                        color: AppColors.ink,
                                        size: 23,
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  tr('Đăng xuất'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.redText,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: AppColors.ink,
                                size: 23,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Debug Mode Section
                  if (kDebugMode) ...[
                    const SizedBox(height: 16),
                    _buildSectionHeading(
                      title: 'Debug',
                      accent: AppColors.coral,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: StickerButton(
                        key: const Key('reset-onboarding-debug-button'),
                        onPressed:
                            _isResettingOnboarding ? null : _resetOnboarding,
                        surfaceColor: _isResettingOnboarding
                            ? AppColors.mutedInk
                            : AppColors.coral,
                        borderColor: AppColors.ink,
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        fontSize: 15,
                        expand: true,
                        icon: _isResettingOnboarding
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.build_rounded),
                        text: 'Reset Onboarding (Debug)',
                        semanticLabel: 'Reset Onboarding (Debug)',
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeading({
    required String title,
    required Color accent,
  }) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: AppColors.ink,
              width: 1.8,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIconBadge({
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.ink,
          width: 1.8,
        ),
      ),
      child: Icon(icon, color: AppColors.ink, size: 22),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.ink,
                    width: 1.8,
                  ),
                ),
                child: Icon(icon, color: AppColors.ink, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageProfileDialog extends ConsumerStatefulWidget {
  const _LanguageProfileDialog({required this.initialProfile});

  final LanguageProfile? initialProfile;

  @override
  ConsumerState<_LanguageProfileDialog> createState() =>
      _LanguageProfileDialogState();
}

class _LanguageProfileDialogState
    extends ConsumerState<_LanguageProfileDialog> {
  String? _nativeLanguageCode;
  String? _learningLanguageCode;
  late String _proficiencyLevel;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _nativeLanguageCode = widget.initialProfile?.nativeLanguageCode;
    _learningLanguageCode = widget.initialProfile?.learningLanguageCode;
    _proficiencyLevel = widget.initialProfile?.proficiencyLevel ?? 'beginner';
  }

  Future<void> _save() async {
    final native = _nativeLanguageCode;
    final learning = _learningLanguageCode;
    if (native == null || learning == null) {
      setState(() => _validationError = tr('Vui lòng chọn đủ hai ngôn ngữ.'));
      return;
    }
    if (native == learning) {
      setState(
        () => _validationError =
            tr('Ngôn ngữ muốn học phải khác ngôn ngữ giao tiếp.'),
      );
      return;
    }

    final saved = await ref.read(languageProfileProvider.notifier).save(
          nativeLanguageCode: native,
          learningLanguageCode: learning,
          proficiencyLevel: _proficiencyLevel,
        );
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(languageProfileProvider);
    return SettingsDialog(
      title: tr('Ngôn ngữ giao tiếp và học'),
      icon: Icons.translate_rounded,
      accentColor: AppColors.blue,
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Khi quét ảnh, từ vựng hiện bằng ngôn ngữ muốn học kèm nghĩa tiếng Việt.'),
            ),
            const SizedBox(height: 16),
            InkSelectField<String>(
              fieldKey: const Key('settings-native-language-field'),
              label: tr('Ngôn ngữ giao tiếp'),
              options: languageOptions(nativeLanguageCodes),
              value: _nativeLanguageCode,
              onChanged: state.isSaving
                  ? null
                  : (value) => setState(() {
                        _nativeLanguageCode = value;
                        _validationError = null;
                      }),
            ),
            const SizedBox(height: 14),
            InkSelectField<String>(
              fieldKey: const Key('settings-learning-language-field'),
              label: tr('Ngôn ngữ muốn học'),
              options: languageOptions({'vi', ...learningLanguageCodes}),
              value: _learningLanguageCode,
              onChanged: state.isSaving
                  ? null
                  : (value) => setState(() {
                        _learningLanguageCode = value;
                        _validationError = null;
                      }),
            ),
            const SizedBox(height: 14),
            InkSelectField<String>(
              fieldKey: const Key('settings-proficiency-level-field'),
              label: tr('Trình độ hiện tại'),
              options: [
                for (final level in supportedProficiencyLevels)
                  InkOption(value: level, label: proficiencyLabel(level)),
              ],
              value: _proficiencyLevel,
              onChanged: state.isSaving
                  ? null
                  : (value) => setState(() => _proficiencyLevel = value),
            ),
            if (_validationError != null || state.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _validationError ?? state.errorMessage!,
                key: const Key('language-profile-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SettingsDialogAction(
          label: tr('Hủy'),
          onPressed:
              state.isSaving ? null : () => Navigator.of(context).pop(false),
          surfaceColor: AppColors.softWhite,
        ),
        SettingsDialogAction(
          actionKey: const Key('save-language-profile-button'),
          label: state.isSaving ? tr('Đang lưu...') : tr('Lưu'),
          onPressed: state.isSaving ? null : _save,
          icon: state.isSaving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_rounded),
          surfaceColor: AppColors.yellow,
        ),
      ],
    );
  }
}
