import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// Which interface language is in use and why.
@immutable
class AppLanguageState {
  const AppLanguageState({
    required this.chosen,
    required this.deviceLanguage,
    required this.deviceLocale,
  });

  /// Null means "follow the device".
  final AppLanguage? chosen;

  /// The supported language the device asks for, or null when it has none.
  final AppLanguage? deviceLanguage;
  final Locale deviceLocale;

  AppLanguage get effective => chosen ?? deviceLanguage ?? AppLanguage.en;

  @override
  bool operator ==(Object other) =>
      other is AppLanguageState &&
      other.chosen == chosen &&
      other.deviceLanguage == deviceLanguage &&
      other.deviceLocale == deviceLocale;

  @override
  int get hashCode => Object.hash(chosen, deviceLanguage, deviceLocale);
}

/// Remembers the choice on this device, so it also applies before signing in.
class AppLanguageStore {
  const AppLanguageStore([this._preferences]);

  static const key = 'app_interface_language';
  final SharedPreferences? _preferences;

  AppLanguage? read() => AppLanguage.fromCode(_preferences?.getString(key));

  Future<void> write(AppLanguage? language) async {
    language == null
        ? await _preferences?.remove(key)
        : await _preferences?.setString(key, language.name);
  }
}

final appLanguageStoreProvider =
    Provider<AppLanguageStore>((_) => const AppLanguageStore());

/// Overridden in tests; the real list comes from the operating system.
final deviceLocalesProvider = Provider<List<Locale> Function()>(
  (_) => () => PlatformDispatcher.instance.locales,
);

final appLanguageProvider =
    NotifierProvider<AppLanguageController, AppLanguageState>(
        AppLanguageController.new);

class AppLanguageController extends Notifier<AppLanguageState> {
  @override
  AppLanguageState build() =>
      _resolve(ref.watch(appLanguageStoreProvider).read());

  AppLanguageState _resolve(AppLanguage? chosen) {
    final locales = ref.read(deviceLocalesProvider)();
    return AppLanguageState(
      chosen: chosen,
      deviceLanguage: AppLanguage.fromLocales(locales),
      deviceLocale: locales.firstOrNull ?? const Locale('en'),
    );
  }

  /// Null follows the device again.
  Future<void> choose(AppLanguage? language) async {
    state = _resolve(language);
    try {
      await ref.read(appLanguageStoreProvider).write(language);
    } catch (error) {
      // The choice still applies to this session.
      debugPrint('Interface language was not saved: ${error.runtimeType}');
    }
  }

  void deviceLocalesChanged() => state = _resolve(state.chosen);
}
