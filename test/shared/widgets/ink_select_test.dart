import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:capy_vocab/core/theme/app_theme.dart';
import 'package:capy_vocab/features/onboarding/domain/entities/language_country_option.dart';
import 'package:capy_vocab/shared/widgets/ink_select.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final all = [for (final it in kLanguageCountries) it.languageCode];

  Future<List<String>> pump(
    WidgetTester tester, {
    ThemeData? theme,
    Size size = const Size(360, 640),
    String value = 'ja',
    bool enabled = true,
    bool inSheet = false,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final picked = <String>[];
    var chosen = value;
    final field = StatefulBuilder(
      builder: (_, setState) => InkSelectField<String>(
        fieldKey: const Key('field'),
        label: 'Ngôn ngữ muốn học',
        options: languageOptions(all),
        value: chosen,
        onChanged: enabled
            ? (code) => setState(() {
                  chosen = code;
                  picked.add(code);
                })
            : null,
      ),
    );
    await tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: inSheet
            ? Builder(
                builder: (context) => TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => Padding(
                        padding: const EdgeInsets.all(16), child: field),
                  ),
                  child: const Text('open'),
                ),
              )
            : Padding(padding: const EdgeInsets.all(16), child: field),
      ),
    ));
    if (inSheet) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }
    return picked;
  }

  Finder row(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkTapBox));

  /// The colours a text is really painted with, theme included.
  void expectReadable(WidgetTester tester, Finder texts) {
    expect(texts, findsWidgets);
    for (final element in texts.evaluate()) {
      final text = element.widget as RichText;
      final box = element.findAncestorWidgetOfExactType<Material>()!.color!;
      expect(AppColors.contrast(text.text.style!.color!, box),
          greaterThanOrEqualTo(4.5),
          reason: text.text.toPlainText());
    }
  }

  // The published app once had a dark theme; its white text landed on the
  // cream field.
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', ThemeData.dark(useMaterial3: true)),
  ]) {
    testWidgets('field and list are readable in a $name theme', (tester) async {
      await pump(tester, theme: theme);
      Finder texts(Finder box) =>
          find.descendant(of: box, matching: find.byType(RichText));
      expectReadable(tester, texts(find.byType(InkTapBox)));
      await tester.tap(find.byKey(const Key('field')));
      await tester.pumpAndSettle();
      expectReadable(
          tester,
          find.descendant(
              of: find.byType(Dialog),
              matching: find.descendant(
                  of: find.byType(InkTapBox),
                  matching: find.byType(RichText))));
    });
  }

  testWidgets('a field that cannot change is grey, readable and silent',
      (tester) async {
    await pump(tester, enabled: false);
    final box = tester.widget<Material>(find
        .descendant(of: find.byType(InkTapBox), matching: find.byType(Material))
        .first);
    expect(box.color, InkTapBox.disabledColor);
    expect(AppColors.contrast(AppColors.mutedInk, InkTapBox.disabledColor),
        greaterThanOrEqualTo(4.5));
    await tester.tap(find.byKey(const Key('field')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets('the list opens above a sheet at ${size.width.toInt()} px',
        (tester) async {
      final picked = await pump(tester, size: size, inSheet: true, value: 'id');
      await tester.tap(find.byKey(const Key('field')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final dialog = tester.getRect(find.byKey(const Key('ink-picker-list')));
      expect(dialog.width, lessThanOrEqualTo(420));
      for (final code in all) {
        final option =
            kLanguageCountries.firstWhere((it) => it.languageCode == code);
        final box = find.descendant(
            of: find.byType(Dialog), matching: row(option.languageName));
        expect(tester.getSize(box).height, greaterThanOrEqualTo(48));
      }
      // The choice is in view, ticked, and the only one with a tick.
      final chosen = tester.getRect(find.descendant(
          of: find.byType(Dialog), matching: row('Tiếng Indonesia')));
      expect(chosen.bottom, lessThanOrEqualTo(dialog.bottom));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.ensureVisible(find.text('Tiếng Việt').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếng Việt').last);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(picked, ['vi']);
      expect(find.text('Tiếng Việt'), findsOneWidget);
    });
  }

  testWidgets('works with the keyboard alone', (tester) async {
    final picked = await pump(tester, size: const Size(1280, 800), value: 'ja');
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.enter);
    expect(find.byType(Dialog), findsOneWidget);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.enter);
    expect(find.byType(Dialog), findsNothing);
    expect(picked, ['ko']);

    await press(LogicalKeyboardKey.enter);
    expect(find.byType(Dialog), findsOneWidget);
    await press(LogicalKeyboardKey.escape);
    expect(find.byType(Dialog), findsNothing);
    expect(picked, ['ko']);
  });

  testWidgets('reads out the field and the choice', (tester) async {
    await pump(tester);
    final semantics = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Ngôn ngữ muốn học, Tiếng Nhật')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    await tester.tap(find.byKey(const Key('field')));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Tiếng Nhật')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Tiếng Hàn')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    semantics.dispose();
  });
}
