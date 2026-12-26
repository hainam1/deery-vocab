import 'dart:async';

import 'package:capy_vocab/features/auth/domain/repositories/auth_repository.dart';
import 'package:capy_vocab/features/auth/presentation/providers/auth_provider.dart';
import 'package:capy_vocab/features/auth/presentation/screens/auth_screen.dart';
import 'package:capy_vocab/features/onboarding/application/onboarding_status_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late _FakeAuth auth;
  late StreamController<AuthState> stream;
  Session? current;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test',
    );
  });
  setUp(() {
    auth = _FakeAuth();
    stream = StreamController<AuthState>(sync: true);
    current = null;
  });
  tearDown(() => stream.close());

  AuthNotifier notifier() {
    final store = MemoryOnboardingStatusStore();
    return AuthNotifier(
      repository: auth,
      initialSession: null,
      onboardingStatusStore: store,
      onboardingStatusRefresher: OnboardingStatusRefresher(
        store: store,
        loadRemoteStatus: (_) async => true,
      ),
      authStates: stream.stream,
      currentSession: () => current,
    );
  }

  void arrive(AuthChangeEvent event, Session? session) {
    current = session;
    stream.add(AuthState(event, session));
  }

  group('AuthNotifier', () {
    test('nhận phiên khi trình duyệt quay về, và khi phiên kết thúc', () async {
      final subject = notifier();
      addTearDown(subject.dispose);
      await subject.signInWithProvider(OAuthProvider.google);
      expect(auth.opened, [OAuthProvider.google]);
      // Waiting for the browser must not lock the form.
      expect(subject.state, const AsyncData<Session?>(null));

      arrive(AuthChangeEvent.signedIn, _session('mai'));
      expect(subject.state.value?.user.id, 'mai');

      final before = subject.state;
      arrive(AuthChangeEvent.tokenRefreshed, _session('mai'));
      expect(identical(subject.state, before), isTrue);

      arrive(AuthChangeEvent.signedOut, null);
      expect(subject.state.value, isNull);
    });

    test('báo rõ khi hủy và khi tài khoản không có email', () {
      final subject = notifier();
      addTearDown(subject.dispose);
      stream.addError(
          const AuthException('Permissions error', code: 'access_denied'));
      expect('${subject.state.error}', 'Bạn đã hủy đăng nhập.');
      stream.addError(const AuthException(
        'Error getting user email from external provider',
        statusCode: 'unexpected_failure',
        code: 'server_error',
      ));
      expect('${subject.state.error}', contains('chưa chia sẻ email'));
    });

    test('không coi lỗi khác là lỗi đăng nhập Google/Facebook', () {
      final subject = notifier();
      addTearDown(subject.dispose);
      stream
        ..addError(const AuthException('expired',
            statusCode: 'otp_expired', code: 'access_denied'))
        ..addError(const AuthException('gone', code: 'refresh_token_not_found'))
        ..addError(StateError('offline'));
      expect(subject.state.hasError, isFalse);

      // An old error in the address bar never ends a live session.
      arrive(AuthChangeEvent.signedIn, _session('mai'));
      stream.addError(const AuthException('x', code: 'access_denied'));
      expect(subject.state.value?.user.id, 'mai');
    });
  });

  testWidgets('hai nút mở đúng nhà cung cấp và hiện lỗi', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        authProvider.overrideWith((ref) => notifier()),
      ],
      child: const MaterialApp(home: AuthScreen(stagingTestMode: false)),
    ));
    await tester.pump();
    await tester.tap(find.text('Đăng nhập bằng Google'));
    await tester.pump();
    await tester.tap(find.text('Đăng nhập bằng Facebook'));
    await tester.pump();
    expect(auth.opened, [OAuthProvider.google, OAuthProvider.facebook]);

    auth.error = const AuthException('off', code: 'provider_disabled');
    await tester.tap(find.text('Đăng nhập bằng Google'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Cách đăng nhập này chưa được bật. Hãy đăng nhập bằng email.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('lỗi có từ trước khi mở màn hình vẫn được báo', (tester) async {
    final subject = notifier();
    stream.addError(const AuthException('no', code: 'access_denied'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        authProvider.overrideWith((ref) => subject),
      ],
      child: const MaterialApp(home: AuthScreen(stagingTestMode: false)),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bạn đã hủy đăng nhập.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}

Session _session(String id) => Session(
      accessToken: 'not-a-jwt',
      tokenType: 'bearer',
      user: User(
        id: id,
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-12-24T00:00:00.000Z',
      ),
    );

class _FakeAuth implements AuthRepository {
  final opened = <OAuthProvider>[];
  Object? error;

  @override
  Future<bool> signInWithOAuth(OAuthProvider provider) async {
    if (error != null) throw error!;
    opened.add(provider);
    return true;
  }

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
