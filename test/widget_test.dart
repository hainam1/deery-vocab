import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:capy_vocab/app.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test',
    );
  });

  testWidgets('App khởi động không lỗi', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: CapyVocabApp()));
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  // Every surface is light: a dark theme put white text on cream.
  testWidgets('máy để chế độ tối vẫn thấy chữ tối trên nền sáng',
      (WidgetTester tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const ProviderScope(child: CapyVocabApp()));
    final theme = Theme.of(tester.element(find.byType(Navigator).first));
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.onSurface.computeLuminance(), lessThan(.1));
  });
}
