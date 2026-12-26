import 'package:capy_vocab/core/i18n/app_language.dart';
import 'package:capy_vocab/core/i18n/app_language_provider.dart';
import 'package:capy_vocab/core/i18n/app_language_scope.dart';
import 'package:capy_vocab/core/i18n/tr.dart';
import 'package:capy_vocab/shared/widgets/app_language_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });
  tearDown(() => AppLanguage.vi.activate());

  List<Override> overrides() => [
        appLanguageStoreProvider
            .overrideWithValue(AppLanguageStore(preferences)),
      ];

  AppLanguage saved() {
    final container = ProviderContainer(overrides: overrides());
    addTearDown(container.dispose);
    return container.read(appLanguageProvider);
  }

  test('giao diện chỉ có tiếng Việt và tiếng Anh, mặc định tiếng Việt', () {
    expect(AppLanguage.values, [AppLanguage.vi, AppLanguage.en]);
    expect(saved(), AppLanguage.vi);
  });

  test('lựa chọn cũ không còn hỗ trợ quay về tiếng Việt', () async {
    await preferences.setString(AppLanguageStore.key, 'ja');
    expect(saved(), AppLanguage.vi);
  });

  testWidgets('chọn tiếng Anh: đổi ngay, giữ chữ đang gõ và được nhớ',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: AppLanguageScope(
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const AppLanguageButton(),
                  const TextField(key: Key('draft')),
                  Builder(builder: (_) => Text(tr('Đăng xuất'))),
                  const _ConstLabel(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Đăng xuất'), findsNWidgets(2));
    await tester.enterText(find.byKey(const Key('draft')), 'đang gõ');
    await tester.tap(find.byKey(const Key('app-language-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-language-vi')), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-language-en')));
    await tester.pumpAndSettle();
    // Both a plain and a const widget switch without leaving the page.
    expect(find.text(AppLanguage.en.catalog['Đăng xuất']!), findsNWidgets(2));
    expect(find.text('đang gõ'), findsOneWidget);
    expect(saved(), AppLanguage.en);
  });
}

class _ConstLabel extends StatelessWidget {
  const _ConstLabel();

  @override
  Widget build(BuildContext context) => Text(tr('Đăng xuất'));
}
