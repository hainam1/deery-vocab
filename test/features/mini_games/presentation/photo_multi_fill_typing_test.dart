import 'dart:convert';
import 'dart:typed_data';

import 'package:capy_vocab/core/theme/app_theme.dart';
import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_question_builder.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_game.dart';
import 'package:capy_vocab/features/mini_games/photo_letter_fill/presentation/screens/photo_multi_fill_screen.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Media implements LibraryMediaLoader {
  static final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  Future<Uint8List> readBytes(String relativePath) async => _png;

  @override
  Future<int> sizeBytes(String relativePath) async => _png.length;
}

LessonMasteryItem _item(String id, String answer) => LessonMasteryItem(
      id: id,
      photoNoteId: 'photo',
      mediaAssetId: 'media',
      imageRelativePath: 'a.jpg',
      imageWidth: 100,
      imageHeight: 100,
      targetId: 'target-$id',
      sourceRevision: '1',
      answer: answer,
      boundingBox:
          LessonNormalizedBoundingBox(x: .2, y: .2, width: .2, height: .2),
    );

void main() {
  final items = [_item('a', 'lip balm'), _item('b', 'cup')];
  Map<String, String>? submitted;

  Future<void> pump(WidgetTester tester) async {
    submitted = null;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: PhotoMultiFillScreen(
            question: BuiltPhotoMultiFillQuestion(
                PhotoMarkerQuestion(id: 'q', targets: [
              for (final (i, item) in items.indexed)
                PhotoMarkerTarget(marker: i + 1, itemId: item.id),
            ])),
            items: items,
            mediaLoader: _Media(),
            onChanged: (_) {},
            onSubmit: (value, _) => submitted = value,
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  Finder field(String id) => find.byKey(Key('photo-multi-fill-input-$id'));
  String cell(WidgetTester tester, String id, int index) => tester
      .widget<Text>(find.descendant(
          of: find.byKey(Key('photo-multi-fill-$id-$index')),
          matching: find.byType(Text)))
      .data!;
  VoidCallback? submit(WidgetTester tester) => tester
      .widget<StickerButton>(find.byKey(const Key('photo-multi-fill-submit')))
      .onPressed;
  Future<void> focus(WidgetTester tester, String id) async {
    final first = find.byKey(Key('photo-multi-fill-$id-0'));
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pump();
  }

  Future<void> compose(WidgetTester tester, String text) async {
    tester.testTextInput.updateEditingValue(TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange(start: 0, end: text.length),
    ));
    await tester.pump();
  }

  testWidgets('the hidden field draws nothing over the boxes', (tester) async {
    await pump(tester);
    await focus(tester, 'a');
    await tester.pumpAndSettle();
    final label = find.descendant(
        of: field('a'), matching: find.text('Nhập từ cho đồ vật số 1'));
    for (final element in label.evaluate()) {
      final style = DefaultTextStyle.of(element)
          .style
          .merge((element.widget as Text).style);
      expect(style.color!.a, 0);
    }
  });

  testWidgets('a keyboard that is still composing fills the boxes',
      (tester) async {
    await pump(tester);
    await focus(tester, 'a');
    await compose(tester, 'lip');
    expect([for (var i = 0; i < 3; i++) cell(tester, 'a', i)].join(), 'lip');
    expect(find.byWidgetPredicate((w) => w is Text && w.data == 'lip'),
        findsNothing);
    await compose(tester, 'lipbalm');
    await focus(tester, 'b');
    await compose(tester, 'cup');
    expect(submit(tester), isNotNull);
    submit(tester)!();
    expect(submitted, {'a': 'lip balm', 'b': 'cup'});
  });

  testWidgets('enter moves to the next word', (tester) async {
    await pump(tester);
    await focus(tester, 'a');
    await tester.enterText(field('a'), 'lipbalm\n');
    await tester.pump();
    expect(tester.widget<TextField>(field('b')).focusNode!.hasFocus, isTrue);
    expect(tester.widget<TextField>(field('a')).controller!.text, 'lipbalm');
  });
}
