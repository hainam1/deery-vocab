import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/app_language.dart';
import 'core/i18n/app_language_scope.dart';
import 'core/routes/app_router.dart';
import 'core/services/supabase_service.dart';
import 'core/services/web_update/web_update.dart';
import 'core/services/word_audio/word_audio_service.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/application/onboarding_status_store.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/legal/terms_gate.dart';
import 'features/library/presentation/widgets/library_sync_runtime.dart';
import 'features/library/presentation/widgets/library_word_audio_runtime.dart';
import 'features/link_challenge/presentation/link_challenge_claim_runtime.dart';
import 'features/mini_games/presentation/widgets/lesson_completion_sync_runtime.dart';
import 'features/chat/presentation/operational_chat_runtime.dart';
import 'features/home/presentation/widgets/daily_mission_runtime.dart';
import 'features/notifications/presentation/widgets/device_notification_runtime.dart';
import 'features/onboarding/presentation/widgets/onboarding_status_runtime.dart';
import 'features/solo_arena/presentation/widgets/arena_invite_host.dart';
import 'shared/motion/ambient_motion.dart';
import 'shared/widgets/top_notification.dart';

class CapyVocabApp extends StatefulWidget {
  const CapyVocabApp({
    this.onboardingStatusStore,
    this.onboardingStatusRefresher,
    super.key,
  });

  final OnboardingStatusStore? onboardingStatusStore;
  final OnboardingStatusRefresher? onboardingStatusRefresher;

  @override
  State<CapyVocabApp> createState() => _CapyVocabAppState();
}

class _CapyVocabAppState extends State<CapyVocabApp> {
  late final OnboardingStatusStore _statusStore;
  late final AppRouter _appRouter;
  late final bool _ownsStatusStore;

  // A failed sign-in also travels on this stream; the sign-in screen reports it.
  Stream<String?> get _authUserIds => SupabaseService.auth.onAuthStateChange
      .map((authState) => authState.session?.user.id)
      .handleError((Object error) => debugPrint('Auth stream error: $error'));

  @override
  void initState() {
    super.initState();
    ProviderScope.containerOf(context, listen: false)
        .read(wordAudioProvider)
        .prepare();
    _ownsStatusStore = widget.onboardingStatusStore == null;
    _statusStore =
        widget.onboardingStatusStore ?? MemoryOnboardingStatusStore();
    _appRouter = AppRouter(
      currentUserId: () => SupabaseService.auth.currentUser?.id,
      authUserIds: _authUserIds,
      authStates: SupabaseService.auth.onAuthStateChange,
      onboardingStatusStore: _statusStore,
    );
  }

  @override
  void dispose() {
    _appRouter.dispose();
    if (_ownsStatusStore) _statusStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget app = OperationalChatRuntime(
      child: LibrarySyncRuntime(
        child: LessonCompletionSyncRuntime(
          child: DailyMissionRuntime(
            currentUserId: () => SupabaseService.auth.currentUser?.id,
            authUserIds: _authUserIds,
            child: AppLanguageScope(
              builder: (context, locale) => MaterialApp.router(
                title: 'Deery Vocab',
                locale: locale,
                supportedLocales: [
                  for (final language in AppLanguage.values) language.locale,
                ],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                builder: (context, child) => DeviceNotificationRuntime(
                  router: _appRouter.router,
                  child: AmbientMotionScope(
                    child: TopNotificationHost(
                      child: ArenaInviteHost(
                        router: _appRouter.router,
                        child: LinkChallengeClaimRuntime(
                          child: LibraryWordAudioRuntime(
                            child: WebUpdateRuntime(
                              router: _appRouter.router,
                              child: Consumer(
                                builder: (context, ref, _) => TermsGate(
                                  currentUserId: () =>
                                      SupabaseService.auth.currentUser?.id,
                                  userIds: _authUserIds,
                                  gateway: SupabaseTermsGateway(
                                      () => SupabaseService.client),
                                  onSignOut: () =>
                                      ref.read(authProvider.notifier).signOut(),
                                  child: child ?? const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                routerConfig: _appRouter.router,
              ),
            ),
          ),
        ),
      ),
    );

    final refresher = widget.onboardingStatusRefresher;
    if (refresher != null) {
      app = OnboardingStatusRuntime(
        currentUserId: () => SupabaseService.auth.currentUser?.id,
        authUserIds: _authUserIds,
        refresher: refresher,
        child: app,
      );
    }
    return app;
  }
}
