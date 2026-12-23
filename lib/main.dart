import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_win/video_player_win_plugin.dart';
import 'core/i18n/app_language.dart';
import 'core/i18n/app_language_provider.dart';
import 'core/services/supabase_service.dart';
import 'features/onboarding/application/onboarding_status_store.dart';
import 'features/onboarding/data/datasources/supabase_onboarding_status_loader.dart';
import 'features/onboarding/presentation/providers/onboarding_status_provider.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/graph_paper_background.dart';
import 'features/language_profile/application/language_profile_store.dart';
import 'features/language_profile/presentation/language_profile_provider.dart';
import 'app.dart';
import 'core/i18n/tr.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    WindowsVideoPlayer.registerWith();
  }

  try {
    await dotenv.load(fileName: 'assets/config/client.config');
  } catch (e) {
    debugPrint('Dotenv load warning: $e');
  }

  AppLanguageStore appLanguageStore;
  try {
    appLanguageStore = AppLanguageStore(await SharedPreferences.getInstance());
  } catch (error) {
    debugPrint('Interface language cache initialization warning: $error');
    appLanguageStore = const AppLanguageStore();
  }
  // Messages can be shown before any widget reads the provider.
  (appLanguageStore.read() ??
          AppLanguage.fromLocales(PlatformDispatcher.instance.locales) ??
          AppLanguage.en)
      .activate();

  late final OnboardingStatusStore onboardingStatusStore;
  try {
    onboardingStatusStore =
        await SharedPreferencesOnboardingStatusStore.create();
  } catch (error) {
    debugPrint('Onboarding cache initialization warning: $error');
    onboardingStatusStore = MemoryOnboardingStatusStore();
  }

  late final LanguageProfileStore languageProfileStore;
  try {
    languageProfileStore = await SharedPreferencesLanguageProfileStore.create();
  } catch (error) {
    debugPrint('Language profile cache initialization warning: $error');
    languageProfileStore = MemoryLanguageProfileStore();
  }

  Widget rootApp;
  try {
    await SupabaseService.initialize();
    final onboardingStatusRefresher = OnboardingStatusRefresher(
      store: onboardingStatusStore,
      loadRemoteStatus: loadSupabaseOnboardingStatus,
    );
    rootApp = ProviderScope(
      overrides: [
        appLanguageStoreProvider.overrideWithValue(appLanguageStore),
        onboardingStatusStoreProvider.overrideWithValue(
          onboardingStatusStore,
        ),
        onboardingStatusRefresherProvider.overrideWithValue(
          onboardingStatusRefresher,
        ),
        languageProfileStoreProvider.overrideWithValue(languageProfileStore),
      ],
      child: CapyVocabApp(
        onboardingStatusStore: onboardingStatusStore,
        onboardingStatusRefresher: onboardingStatusRefresher,
      ),
    );
  } catch (e) {
    debugPrint('❌ Supabase initialization error: $e');
    rootApp = MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: GraphPaperScaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr('Ứng dụng chưa được cấu hình máy chủ hợp lệ.'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  runApp(rootApp);
}
