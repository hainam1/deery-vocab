import 'dart:ui';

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
  var deviceLocales = <Locale>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    deviceLocales = [const Locale('ja', 'JP'), const Locale('en')];
  });
  tearDown(() => AppLanguage.vi.activate());

  List<Override> overrides() => [
        appLanguageStoreProvider
            .overrideWithValue(AppLanguageStore(preferences)),
        deviceLocalesProvider.overrideWithValue(() => deviceLocales),
      ];

  ProviderContainer container() {
    final result = ProviderContainer(overrides: overrides());
    addTearDown(result.dispose);
    return result;
  }

  test('mặc định theo ngôn ngữ máy, kể cả khi máy đổi ngôn ngữ', () {
    final ref = container();
    expect(ref.read(appLanguageProvider).chosen, isNull);
    expect(ref.read(appLanguageProvider).effective, AppLanguage.ja);

    deviceLocales = [const Locale('fr', 'CA')];
    ref.read(appLanguageProvider.notifier).deviceLocalesChanged();
    expect(ref.read(appLanguageProvider).effective, AppLanguage.fr);
  });

  test('máy dùng ngôn ngữ chưa hỗ trợ thì dùng tiếng Anh', () {
    deviceLocales = [const Locale('de')];
    final state = container().read(appLanguageProvider);
    expect(state.deviceLanguage, isNull);
    expect(state.effective, AppLanguage.en);
  });

  test('ưu tiên ngôn ngữ được hỗ trợ tiếp theo trong danh sách của máy', () {
    deviceLocales = [const Locale('de'), const Locale('ko', 'KR')];
    expect(container().read(appLanguageProvider).effective, AppLanguage.ko);
  });

  test('lựa chọn được nhớ và có thể quay lại theo máy', () async {
    final first = container();
    await first.read(appLanguageProvider.notifier).choose(AppLanguage.es);
    expect(container().read(appLanguageProvider).effective, AppLanguage.es);

    await first.read(appLanguageProvider.notifier).choose(null);
    expect(preferences.containsKey(AppLanguageStore.key), isFalse);
    expect(container().read(appLanguageProvider).effective, AppLanguage.ja);
  });

  test('mã ngôn ngữ hỏng trong bộ nhớ được bỏ qua', () async {
    await preferences.setString(AppLanguageStore.key, 'xx');
    expect(container().read(appLanguageProvider).chosen, isNull);
  });

  group('bảng chọn', () {
    Future<void> pumpApp(WidgetTester tester) async {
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
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, String key) =>
        tester.getTopLeft(find.byKey(Key(key))).dy;

    testWidgets('ngôn ngữ của máy đứng đầu và chỉ xuất hiện một lần',
        (tester) async {
      await pumpApp(tester);
      expect(find.text(AppLanguage.ja.catalog['Đăng xuất']!), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('app-language-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app-language-ja')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('app-language-device')),
          matching: find.text('日本語'),
        ),
        findsOneWidget,
      );
      for (final code in ['vi', 'en']) {
        expect(
          top(tester, 'app-language-device'),
          lessThan(top(tester, 'app-language-$code')),
        );
      }
    });

    testWidgets('tìm không dấu rồi chọn, giữ nguyên chữ đang gõ',
        (tester) async {
      await pumpApp(tester);
      await tester.enterText(find.byKey(const Key('draft')), 'đang gõ');
      await tester.tap(find.byKey(const Key('app-language-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('app-language-search')), 'tieng viet');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-language-device')), findsNothing);
      expect(find.byKey(const Key('app-language-en')), findsNothing);

      await tester.tap(find.byKey(const Key('app-language-vi')));
      await tester.pumpAndSettle();
      // Both a plain and a const widget switch without leaving the page.
      expect(find.text('Đăng xuất'), findsNWidgets(2));
      expect(find.text('đang gõ'), findsOneWidget);
      expect(preferences.getString(AppLanguageStore.key), 'vi');
    });

    testWidgets('báo rõ khi không có ngôn ngữ khớp', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('app-language-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('app-language-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(
        find.text(AppLanguage.ja.catalog['Không tìm thấy ngôn ngữ phù hợp.']!),
        findsOneWidget,
      );
    });

    testWidgets('máy chưa có bản dịch vẫn hiện ở đầu kèm giải thích',
        (tester) async {
      deviceLocales = [const Locale('de', 'DE')];
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('app-language-button')));
      await tester.pumpAndSettle();
      final row = find.byKey(const Key('app-language-device'));
      expect(find.descendant(of: row, matching: find.text('de-DE')),
          findsOneWidget);
      expect(find.byKey(const Key('app-language-en')), findsOneWidget);
    });

    testWidgets('đổi ngôn ngữ máy khi app đang mở', (tester) async {
      await pumpApp(tester);
      deviceLocales = [const Locale('ko')];
      tester.binding.handleLocaleChanged();
      await tester.pumpAndSettle();
      expect(find.text(AppLanguage.ko.catalog['Đăng xuất']!), findsNWidgets(2));
    });
  });
}

class _ConstLabel extends StatelessWidget {
  const _ConstLabel();

  @override
  Widget build(BuildContext context) => Text(tr('Đăng xuất'));
}
