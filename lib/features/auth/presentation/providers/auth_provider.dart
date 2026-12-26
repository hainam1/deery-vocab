import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/services/supabase_service.dart';
import '../../../onboarding/application/onboarding_status_store.dart';
import '../../../onboarding/presentation/providers/onboarding_status_provider.dart';
import '../../data/repositories/email_confirmation_gateway.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../../../core/i18n/tr.dart';

enum AuthFailureType {
  wrongPassword,
  emailAlreadyExists,
  emailNotConfirmed,
  rateLimited,
  weakPassword,
  samePassword,
  invalidRecovery,
  socialSignIn,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.type, this.message);

  factory AuthFailure.from(Object error) {
    if (error is AuthException) {
      switch (error.code) {
        case 'invalid_credentials':
          return AuthFailure(
            AuthFailureType.wrongPassword,
            tr('Mật khẩu không đúng.'),
          );
        case 'email_exists':
        case 'user_already_exists':
          return AuthFailure(
            AuthFailureType.emailAlreadyExists,
            tr('Email này đã tồn tại. Vui lòng đăng ký bằng email khác.'),
          );
        case 'email_not_confirmed':
          return AuthFailure(
            AuthFailureType.emailNotConfirmed,
            tr('Email chưa được xác nhận.'),
          );
        case 'over_request_rate_limit':
        case 'over_email_send_rate_limit':
          return AuthFailure(
            AuthFailureType.rateLimited,
            tr('Bạn thao tác quá nhanh. Vui lòng chờ một phút rồi thử lại.'),
          );
        case 'weak_password':
          return AuthFailure(
            AuthFailureType.weakPassword,
            tr('Mật khẩu chưa đáp ứng yêu cầu bảo mật.'),
          );
        case 'same_password':
          return AuthFailure(
            AuthFailureType.samePassword,
            tr('Mật khẩu mới phải khác mật khẩu hiện tại.'),
          );
        case 'provider_disabled':
          return AuthFailure(
            AuthFailureType.socialSignIn,
            tr('Cách đăng nhập này chưa được bật. Hãy đăng nhập bằng email.'),
          );
        case 'otp_expired':
        case 'flow_state_expired':
        case 'bad_code_verifier':
        case 'pkce_verification_failed':
          return AuthFailure(
            AuthFailureType.invalidRecovery,
            tr('Liên kết đặt lại mật khẩu không hợp lệ hoặc đã hết hạn.'),
          );
      }

      if (error.statusCode == '429') {
        return AuthFailure(
          AuthFailureType.rateLimited,
          tr('Bạn thao tác quá nhanh. Vui lòng chờ một phút rồi thử lại.'),
        );
      }
    }

    return AuthFailure(
      AuthFailureType.unknown,
      tr('Đã xảy ra lỗi xác thực. Vui lòng thử lại.'),
    );
  }

  /// A Google or Facebook sign-in that came back with an error. Null for the
  /// other errors on the session stream, such as an expired email link.
  static AuthFailure? fromCallback(Object error) {
    if (error is! AuthException) return null;
    final reason = error.statusCode;
    if (reason == 'otp_expired') return null;
    final String message;
    switch (error.code) {
      case 'access_denied' when reason == null:
        message = tr('Bạn đã hủy đăng nhập.');
      case 'access_denied' || 'server_error' || 'invalid_request':
        message = error.message.toLowerCase().contains('email')
            ? tr(
                'Tài khoản này chưa chia sẻ email. Hãy cho phép email hoặc đăng nhập bằng cách khác.')
            : tr('Chưa đăng nhập được. Vui lòng thử lại.');
      default:
        return null;
    }
    return AuthFailure(AuthFailureType.socialSignIn, message);
  }

  final AuthFailureType type;
  final String message;

  @override
  String toString() => message;
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(),
);

class AuthNotifier extends StateNotifier<AsyncValue<Session?>> {
  AuthNotifier({
    required AuthRepository repository,
    required Session? initialSession,
    required OnboardingStatusStore onboardingStatusStore,
    required OnboardingStatusRefresher onboardingStatusRefresher,
    Stream<AuthState>? authStates,
    Session? Function()? currentSession,
  })  : _repository = repository,
        _onboardingStatusStore = onboardingStatusStore,
        _onboardingStatusRefresher = onboardingStatusRefresher,
        super(AsyncData(initialSession)) {
    if (currentSession == null) return;
    // A social sign-in ends in the browser, not in a call made here. The stream
    // replays its history, so the session itself is always read live.
    _authStates = authStates?.listen(
      (_) => _follow(currentSession()),
      onError: (Object error, StackTrace stackTrace) {
        if (state.isLoading || currentSession() != null) return;
        final failure = AuthFailure.fromCallback(error);
        if (failure != null) state = AsyncError(failure, stackTrace);
      },
    );
  }

  StreamSubscription<AuthState>? _authStates;

  void _follow(Session? session) {
    if (state.isLoading) return;
    if (session?.user.id == state.valueOrNull?.user.id) return;
    state = AsyncData(session);
  }

  @override
  void dispose() {
    unawaited(_authStates?.cancel());
    super.dispose();
  }

  final AuthRepository _repository;
  final OnboardingStatusStore _onboardingStatusStore;
  final OnboardingStatusRefresher _onboardingStatusRefresher;

  Future<Session?> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (state.isLoading) return null;
    state = const AsyncLoading();

    try {
      final response = await _repository.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      state = AsyncData(response.session);
      final userId = response.session?.user.id;
      if (userId != null) {
        unawaited(_onboardingStatusRefresher.refresh(userId));
      }
      return response.session;
    } catch (error, stackTrace) {
      state = AsyncError(AuthFailure.from(error), stackTrace);
      return null;
    }
  }

  Future<Session?> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (state.isLoading) return null;
    state = const AsyncLoading();

    try {
      final response = await _repository.signUpWithEmailAndPassword(
        email: email.trim(),
        password: password,
        displayName: displayName.trim(),
      );
      final userId = response.user?.id;
      if (userId != null) {
        await _onboardingStatusStore.setStatus(
          userId,
          OnboardingStatus.incomplete,
        );
      }
      state = AsyncData(response.session);
      return response.session;
    } catch (error, stackTrace) {
      state = AsyncError(AuthFailure.from(error), stackTrace);
      return null;
    }
  }

  /// Opens the provider's page. The session arrives through the auth stream
  /// once the person comes back to the app.
  Future<void> signInWithProvider(OAuthProvider provider) async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    try {
      final opened = await _repository.signInWithOAuth(provider);
      if (!mounted) return;
      state = opened
          ? const AsyncData(null)
          : AsyncError(
              AuthFailure(
                AuthFailureType.socialSignIn,
                tr('Chưa đăng nhập được. Vui lòng thử lại.'),
              ),
              StackTrace.current,
            );
    } catch (error, stackTrace) {
      if (mounted) state = AsyncError(AuthFailure.from(error), stackTrace);
    }
  }

  Future<void> signOut() async {
    if (state.isLoading) return;
    state = const AsyncLoading();

    try {
      await _repository.signOut();
      state = const AsyncData(null);
    } catch (error, stackTrace) {
      state = AsyncError(AuthFailure.from(error), stackTrace);
    }
  }
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<Session?>>((ref) {
  return AuthNotifier(
    repository: ref.watch(authRepositoryProvider),
    initialSession: SupabaseService.auth.currentSession,
    authStates: SupabaseService.auth.onAuthStateChange,
    currentSession: () => SupabaseService.auth.currentSession,
    onboardingStatusStore: ref.watch(onboardingStatusStoreProvider),
    onboardingStatusRefresher: ref.watch(onboardingStatusRefresherProvider),
  );
});

class PasswordRecoveryNotifier extends StateNotifier<AsyncValue<void>> {
  PasswordRecoveryNotifier(this._repository) : super(const AsyncData(null));

  final AuthRepository _repository;

  Future<bool> sendResetEmail(String email) => _run(
        () => _repository.sendPasswordResetEmail(email.trim()),
      );

  Future<bool> updatePassword(String password) => _run(
        () => _repository.updatePassword(password),
      );

  void clear() => state = const AsyncData(null);

  Future<bool> _run(Future<void> Function() action) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();

    try {
      await action();
      state = const AsyncData(null);
      return true;
    } catch (error, stackTrace) {
      state = AsyncError(AuthFailure.from(error), stackTrace);
      return false;
    }
  }
}

final passwordRecoveryProvider =
    StateNotifierProvider<PasswordRecoveryNotifier, AsyncValue<void>>((ref) {
  return PasswordRecoveryNotifier(ref.watch(authRepositoryProvider));
});

class EmailConfirmationNotifier extends StateNotifier<AsyncValue<void>> {
  EmailConfirmationNotifier(this._gateway) : super(const AsyncData(null));

  final EmailConfirmationGateway _gateway;

  Future<bool> resend(String email) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    try {
      await _gateway.resendSignUpConfirmation(email.trim());
      state = const AsyncData(null);
      return true;
    } catch (error, stackTrace) {
      state = AsyncError(AuthFailure.from(error), stackTrace);
      return false;
    }
  }
}

final emailConfirmationProvider =
    StateNotifierProvider<EmailConfirmationNotifier, AsyncValue<void>>((ref) {
  return EmailConfirmationNotifier(ref.watch(emailConfirmationGatewayProvider));
});
