import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../application/language_profile_store.dart';
import '../data/language_profile_repository.dart';
import '../domain/entities/language_profile.dart';
import '../../../core/i18n/tr.dart';

final languageProfileStoreProvider = Provider<LanguageProfileStore>((ref) {
  final store = MemoryLanguageProfileStore();
  ref.onDispose(store.dispose);
  return store;
});

final languageProfileRepositoryProvider = Provider<LanguageProfileRepository>(
  (ref) => SupabaseLanguageProfileRepository(),
);

final currentLanguageProfileUserIdProvider = Provider<String?>((ref) {
  final authState = ref.watch(authProvider);
  return authState.valueOrNull?.user.id ??
      SupabaseService.auth.currentSession?.user.id;
});

class LanguageProfileState {
  const LanguageProfileState({
    this.profile,
    this.isRefreshing = false,
    this.isSaving = false,
    this.errorMessage,
  });

  final LanguageProfile? profile;
  final bool isRefreshing;
  final bool isSaving;
  final String? errorMessage;

  LanguageProfileState copyWith({
    LanguageProfile? profile,
    bool? isRefreshing,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LanguageProfileState(
      profile: profile ?? this.profile,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class LanguageProfileNotifier extends StateNotifier<LanguageProfileState> {
  LanguageProfileNotifier({
    required String? userId,
    required LanguageProfileStore store,
    required LanguageProfileRepository repository,
  })  : _userId = userId,
        _store = store,
        _repository = repository,
        super(LanguageProfileState(
          profile: userId == null ? null : store.profileFor(userId),
        )) {
    if (userId == null) return;
    _store.addListener(_readStore);
    unawaited(refresh());
  }

  final String? _userId;
  final LanguageProfileStore _store;
  final LanguageProfileRepository _repository;

  /// Onboarding writes the first profile straight to the store.
  void _readStore() {
    final profile = _store.profileFor(_userId!);
    if (profile != null && profile != state.profile) {
      state = state.copyWith(profile: profile, clearError: true);
    }
  }

  @override
  void dispose() {
    _store.removeListener(_readStore);
    super.dispose();
  }

  Future<void>? _refresh;

  /// Callers during a refresh wait for its result.
  Future<void> refresh() =>
      _refresh ??= _load().whenComplete(() => _refresh = null);

  Future<void> _load() async {
    final userId = _userId;
    if (userId == null) return;
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final profile = await _repository.load(userId);
      if (profile == null) {
        await _store.removeProfile(userId);
      } else {
        await _store.setProfile(profile);
      }
      state = LanguageProfileState(profile: profile);
    } catch (_) {
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: tr('Không thể tải hồ sơ ngôn ngữ.'),
      );
    }
  }

  Future<bool> save({
    required String nativeLanguageCode,
    required String learningLanguageCode,
    required String proficiencyLevel,
  }) async {
    final userId = _userId;
    if (userId == null || state.isSaving) return false;
    final profile = LanguageProfile(
      userId: userId,
      nativeLanguageCode: nativeLanguageCode,
      learningLanguageCode: learningLanguageCode,
      proficiencyLevel: proficiencyLevel,
    );
    if (!profile.isValid) {
      state = state.copyWith(
        errorMessage:
            tr('Ngôn ngữ giao tiếp và ngôn ngữ muốn học phải khác nhau.'),
      );
      return false;
    }

    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await _repository.save(profile);
      await _store.setProfile(profile);
      state = LanguageProfileState(profile: profile);
      return true;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: tr('Không thể lưu hồ sơ ngôn ngữ. Vui lòng thử lại.'),
      );
      return false;
    }
  }
}

final languageProfileProvider =
    StateNotifierProvider<LanguageProfileNotifier, LanguageProfileState>((ref) {
  return LanguageProfileNotifier(
    userId: ref.watch(currentLanguageProfileUserIdProvider),
    store: ref.watch(languageProfileStoreProvider),
    repository: ref.watch(languageProfileRepositoryProvider),
  );
});
