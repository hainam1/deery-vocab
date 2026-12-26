import 'package:capy_vocab/features/auth/data/repositories/account_phone_verification_gateway.dart';
import 'package:capy_vocab/features/settings/data/account_contact_repository.dart';
import 'package:capy_vocab/features/settings/domain/account_contact_settings.dart';
import 'package:capy_vocab/features/settings/presentation/providers/account_contact_provider.dart';
import 'package:capy_vocab/features/settings/presentation/widgets/account_contact_section.dart';
import 'package:capy_vocab/features/settings/presentation/widgets/settings_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('email visibility remains and every SMS control is hidden',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final repository = _Repository(
      email: 'long.account.address.for.narrow.screens@example.com',
    );
    final gateway = _PhoneGateway();
    final notifier = AccountContactNotifier(
      repository: repository,
      phoneGateway: gateway,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountContactProvider.overrideWith((ref) => notifier),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: AccountContactSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(repository.email), findsOneWidget);
    expect(find.byKey(const Key('change-email-tile')).hitTestable(),
        findsOneWidget);
    expect(
      tester
          .widget<SettingsToggle>(
            find.byKey(const Key('show-email-to-friends-switch')),
          )
          .value,
      isFalse,
    );
    expect(find.byKey(const Key('change-phone-tile')), findsNothing);
    expect(
      find.byKey(const Key('show-phone-to-friends-switch')),
      findsNothing,
    );
    expect(find.byKey(const Key('request-phone-change')), findsNothing);
    expect(gateway.requestedPhone, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a server without contact sharing still shows the email',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountContactProvider.overrideWith(
            (ref) => AccountContactNotifier(
              repository: _Repository(friendVisibilityAvailable: false),
              phoneGateway: _PhoneGateway(),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AccountContactSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('owner@example.com'), findsOneWidget);
    expect(find.byKey(const Key('change-email-tile')), findsOneWidget);
    expect(
      find.byKey(const Key('show-email-to-friends-switch')),
      findsNothing,
    );
  });

  testWidgets('a Facebook account without an email can add one, no password',
      (tester) async {
    final repository = _Repository(email: '');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountContactProvider.overrideWith(
            (ref) => AccountContactNotifier(
              repository: repository,
              phoneGateway: _PhoneGateway(),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AccountContactSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chưa liên kết email'), findsOneWidget);
    expect(find.text('Chưa xác nhận'), findsNothing);
    await tester.tap(find.byKey(const Key('change-email-tile')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('current-password-for-email-field')),
      findsNothing,
    );
    await tester.enterText(
      find.byKey(const Key('new-email-field')),
      'new@example.com',
    );
    await tester.tap(find.byKey(const Key('submit-email-change')));
    await tester.pumpAndSettle();
    expect(repository.requestedEmail, 'new@example.com');
  });
}

class _PhoneGateway implements AccountPhoneVerificationGateway {
  String? requestedPhone;
  String? currentPassword;

  @override
  String? get verifiedPhone => null;

  @override
  Future<void> requestCode(String phone, {String? currentPassword}) async {
    requestedPhone = phone;
    this.currentPassword = currentPassword;
  }

  @override
  Future<void> verifyCode(
      {required String phone, required String code}) async {}
}

class _Repository implements AccountContactRepository {
  _Repository({
    this.friendVisibilityAvailable = true,
    this.email = 'owner@example.com',
  });

  final String email;
  String? requestedEmail;

  final bool friendVisibilityAvailable;

  @override
  Future<AccountContactSettings> load() async {
    return AccountContactSettings(
      email: email,
      phone: '+84987654321',
      emailConfirmed: email.isNotEmpty,
      phoneConfirmed: true,
      showEmailToFriends: false,
      showPhoneToFriends: false,
      friendVisibilityAvailable: friendVisibilityAvailable,
    );
  }

  @override
  Future<void> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async {
    requestedEmail = email;
  }

  @override
  Future<AccountContactSettings> updateVisibility({
    required bool showEmail,
    required bool showPhone,
  }) async =>
      load();
}
