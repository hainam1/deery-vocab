import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// Remembers the choice on this device, so it also applies before signing in.
class AppLanguageStore {
  const AppLanguageStore([this._preferences]);

  static const key = 'app_interface_language';
  final SharedPreferences? _preferences;

  /// Vietnamese until someone picks English.
  AppLanguage read() =>
      AppLanguage.fromCode(_preferences?.getString(key)) ?? AppLanguage.vi;

  Future<void> write(AppLanguage language) async =>
      _preferences?.setString(key, language.name);
}

final appLanguageStoreProvider =
    Provider<AppLanguageStore>((_) => const AppLanguageStore());

final appLanguageProvider =
    NotifierProvider<AppLanguageController, AppLanguage>(
        AppLanguageController.new);

class AppLanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => ref.watch(appLanguageStoreProvider).read();

  Future<void> choose(AppLanguage language) async {
    state = language;
    try {
      await ref.read(appLanguageStoreProvider).write(language);
    } catch (error) {
      // The choice still applies to this session.
      debugPrint('Interface language was not saved: ${error.runtimeType}');
    }
  }
}
