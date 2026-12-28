import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_question_builder.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_game.dart';
import 'package:capy_vocab/features/mini_games/photo_letter_fill/presentation/screens/photo_letter_fill_screen.dart';
import 'package:capy_vocab/features/mini_games/presentation/widgets/lesson_photo_view.dart';
import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:capy_vocab/features/mini_games/photo_letter_fill/presentation/screens/photo_multi_fill_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('each bulb reveals three hints independently and restores levels',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final items = [_item('apple', 'Apple', .1), _item('cup', 'la taza', .5)];
    final question =
        BuiltPhotoMultiFillQuestion(PhotoMarkerQuestion(id: 'hints', targets: [
      PhotoMarkerTarget(marker: 1, itemId: 'apple'),
      PhotoMarkerTarget(marker: 2, itemId: 'cup')
    ]));
    String? draft;
    Set<String>? shown;
    Widget game({String? saved}) => _app(PhotoMultiFillScreen(
        question: question,
        items: items,
        mediaLoader: const _MemoryMediaLoader(),
        initialDraftJson: saved,
        onChanged: (value) => draft = value,
        onSubmit: (_, answersShown) => shown = answersShown,
        loadHints: (item) async => item.id == 'apple'
            ? const LessonWordHints(
                meaningVi: 'Quả táo', phonetic: '/ˈæp.əl/ · Pl. apples')
            : const LessonWordHints(phonetic: ' · Pl. tazas')));
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    final appleBulb = find.byKey(const Key('photo-fill-hint-apple'));
    expect(find.textContaining('Quả táo'), findsNothing);
    await tester.ensureVisible(appleBulb);
    await tester.tap(appleBulb);
    await tester.pumpAndSettle();
    expect(find.text('Nghĩa: Quả táo'), findsOneWidget);
    expect(find.textContaining('Phiên âm:'), findsNothing);
    expect(find.byKey(const Key('photo-fill-hint-panel-cup')), findsNothing);
    await tester.tap(appleBulb);
    await tester.pumpAndSettle();
    expect(find.text('Phiên âm: /ˈæp.əl/'), findsOneWidget);
    expect(find.text('Từ vựng: Apple'), findsNothing);
    expect(find.textContaining('apples'), findsNothing);
    await tester.tap(appleBulb);
    await tester.pumpAndSettle();
    expect(find.text('Từ vựng: Apple'), findsOneWidget);
    // Saved with a plural before English went without it.
    expect(find.textContaining('Số nhiều'), findsNothing);
    expect(tester.widget<StickerButton>(appleBulb).onPressed, isNotNull);
    expect(
        tester
            .widget<TextField>(
                find.byKey(const Key('photo-multi-fill-input-apple')))
            .controller!
            .text,
        isEmpty);
    expect(jsonDecode(draft!)['hint_levels'], {'apple': 3, 'cup': 0});
    for (final (id, text) in [('apple', 'Apple'), ('cup', 'lataza')]) {
      await tester.enterText(
          find.byKey(Key('photo-multi-fill-input-$id')), text);
    }
    await tester.pump();
    final submit = find.byKey(const Key('photo-multi-fill-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    expect(shown, {'apple'});
    final saved = draft;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(game(saved: saved));
    await tester.pumpAndSettle();
    expect(find.text('Từ vựng: Apple'), findsNothing);
    await tester.ensureVisible(appleBulb);
    await tester.tap(appleBulb);
    await tester.pumpAndSettle();
    expect(find.text('Từ vựng: Apple'), findsOneWidget);
    final cupBulb = find.byKey(const Key('photo-fill-hint-cup'));
    await tester.ensureVisible(cupBulb);
    await tester.tap(cupBulb);
    await tester.pumpAndSettle();
    expect(find.text('Nghĩa: Chưa có nghĩa tiếng Việt.'), findsOneWidget);
    await tester.tap(cupBulb);
    await tester.pumpAndSettle();
    expect(find.text('Phiên âm: Chưa có phiên âm.'), findsOneWidget);
    await tester.tap(cupBulb);
    await tester.pumpAndSettle();
    expect(find.text('Từ vựng: la taza'), findsOneWidget);
    expect(find.text('Số nhiều: tazas'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Từ vựng: la taza'), findsOneWidget);
    // Replaying the third hint starts a fresh five-second reading window.
    await tester.tap(cupBulb);
    await tester.pumpAndSettle();
    expect(jsonDecode(draft!)['hint_levels'], {'apple': 3, 'cup': 3});
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Từ vựng: Apple'), findsNothing);
    expect(find.text('Từ vựng: la taza'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const Key('photo-fill-hint-panel-cup')), findsNothing);
    expect(tester.widget<StickerButton>(cupBulb).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo marker badge stays legible when its bbox is tiny',
      (tester) async {
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 320,
          child: LessonPhotoView(
            mediaLoader: const _MemoryMediaLoader(),
            relativePath: 'capy_scans/photo.jpg',
            imageWidth: 4000,
            imageHeight: 3000,
            markers: [
              LessonPhotoMarker(
                box: LessonNormalizedBoundingBox(
                  x: 0.99,
                  y: 0.01,
                  width: 0.005,
                  height: 0.005,
                ),
                semanticLabel: 'Đồ vật số 1',
                number: 1,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final badge = find.byKey(const Key('lesson-photo-marker-badge-1'));
    expect(badge, findsOneWidget);
    expect(tester.getSize(badge), const Size.square(30));
    final badgeDecoration =
        tester.widget<Container>(badge).decoration! as BoxDecoration;
    expect(badgeDecoration.color, AppColors.yellow);
    expect(badgeDecoration.border!.top.color, AppColors.ink);

    // The number stands beside the object, never on it.
    final frame = find.byKey(const Key('lesson-photo-marker-frame-1'));
    expect(tester.getRect(badge).overlaps(tester.getRect(frame)), isFalse);

    final decodedImage = tester.widget<Image>(find.byType(Image));
    final resizedImage = decodedImage.image as ResizeImage;
    expect(resizedImage.width, allOf(greaterThan(0), lessThan(4000)));
    expect(resizedImage.height, allOf(greaterThan(0), lessThan(3000)));
    expect(find.byType(RepaintBoundary), findsWidgets);
  });

  for (final (photo, name) in [
    (const Color(0xFFFFFFFF), 'light'),
    (const Color(0xFF101010), 'dark'),
    (AppColors.yellow, 'yellow'),
  ]) {
    testWidgets('marker outlines leave the object visible on a $name photo',
        (tester) async {
      final loader = await tester.runAsync(() => _solidPhoto(photo));
      final canvas = GlobalKey();
      // Large, small, and in the corner of the photo.
      final boxes = [
        LessonNormalizedBoundingBox(x: .1, y: .3, width: .3, height: .4),
        LessonNormalizedBoundingBox(x: .6, y: .3, width: .05, height: .05),
        LessonNormalizedBoundingBox(x: 0, y: 0, width: .1, height: .1),
      ];
      await tester.pumpWidget(_app(RepaintBoundary(
        key: canvas,
        child: SizedBox(
          width: 304,
          child: LessonPhotoView(
            mediaLoader: loader!,
            relativePath: 'capy_scans/photo.jpg',
            imageWidth: 100,
            imageHeight: 100,
            markers: [
              for (final (index, box) in boxes.indexed)
                LessonPhotoMarker(
                    box: box, semanticLabel: 'object', number: index + 1),
            ],
          ),
        ),
      )));
      await tester.pumpAndSettle();
      await tester.runAsync(() => precacheImage(
          tester.widget<Image>(find.byType(Image)).image,
          canvas.currentContext!));
      await tester.pumpAndSettle();

      final origin = tester.getTopLeft(find.byKey(canvas));
      final pixels = (await tester.runAsync(() async {
        final image = await (canvas.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
        return (
          await image.toByteData(format: ui.ImageByteFormat.rawRgba),
          image.width
        );
      }))!;
      Color at(Offset point) {
        final local = point - origin;
        final start = (local.dy.floor() * pixels.$2 + local.dx.floor()) * 4;
        final data = pixels.$1!;
        return Color.fromARGB(255, data.getUint8(start),
            data.getUint8(start + 1), data.getUint8(start + 2));
      }

      final photoRect = tester.getRect(find.byType(Image));
      for (final (index, box) in boxes.indexed) {
        final object = Rect.fromLTWH(
          photoRect.left + box.x * photoRect.width,
          photoRect.top + box.y * photoRect.height,
          box.width * photoRect.width,
          box.height * photoRect.height,
        );
        for (final offset in [
          Offset.zero,
          Offset(object.width / 4, object.height / 4),
          Offset(-object.width / 5, object.height / 5),
        ]) {
          expect(at(object.center + offset), photo,
              reason: 'object ${index + 1} is covered at $offset');
        }
        // Dark, yellow, dark: one of them stands out on any photo.
        final right = tester
            .getRect(find.byKey(Key('lesson-photo-marker-frame-${index + 1}')))
            .centerRight;
        expect(at(right.translate(-.5, 0)), AppColors.ink);
        expect(at(right.translate(-2.5, 0)), AppColors.yellow);
        expect(at(right.translate(-4.5, 0)), AppColors.ink);
      }
    });
  }

  test('numbers avoid every object and each other when there is room', () {
    const photo = Size(300, 300);
    final frames = [
      for (final box in [
        LessonNormalizedBoundingBox(x: .4, y: .5, width: .05, height: .05),
        LessonNormalizedBoundingBox(x: .5, y: .5, width: .05, height: .05),
        LessonNormalizedBoundingBox(x: .4, y: .62, width: .05, height: .05),
        LessonNormalizedBoundingBox(x: 0, y: 0, width: .3, height: .3),
      ])
        lessonMarkerFrame(box, photo),
    ];
    final badges = lessonMarkerBadges(frames, photo);
    expect(badges, hasLength(4));
    for (final (index, badge) in badges.indexed) {
      expect((Offset.zero & photo).expandToInclude(badge), Offset.zero & photo);
      for (final frame in frames) {
        expect(badge.overlaps(frame), isFalse, reason: 'number ${index + 1}');
      }
      for (final other in badges.skip(index + 1)) {
        expect(badge.overlaps(other), isFalse, reason: 'number ${index + 1}');
      }
    }
    // An object as large as the photo leaves no room: stay in its corner.
    expect(
      lessonMarkerBadges([Offset.zero & photo], photo).single.topLeft,
      Offset.zero,
    );
  });

  testWidgets(
      'numbered fill restores blank cells, wraps and submits word spaces',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final items = [_item('ice', 'Ice cream', .1), _item('cup', 'Cup', .5)];
    final question =
        BuiltPhotoMultiFillQuestion(PhotoMarkerQuestion(id: 'multi', targets: [
      PhotoMarkerTarget(marker: 1, itemId: 'ice'),
      PhotoMarkerTarget(marker: 2, itemId: 'cup'),
    ]));
    Map<String, String>? submitted;
    String? draft;
    await tester.pumpWidget(_app(PhotoMultiFillScreen(
      question: question,
      items: items,
      mediaLoader: const _MemoryMediaLoader(),
      initialDraftJson:
          '{"question_id":"multi","letters":{"cup":["c","u","p"]}}',
      onChanged: (value) => draft = value,
      onSubmit: (value, _) => submitted = value,
    )));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(
        find.byKey(const Key('lesson-photo-marker-badge-1')), findsOneWidget);
    expect(
        find.byKey(const Key('lesson-photo-marker-badge-2')), findsOneWidget);
    expect(
        tester
            .widget<StickerButton>(
                find.byKey(const Key('photo-multi-fill-submit')))
            .onPressed,
        isNull);
    final field = find.byKey(const Key('photo-multi-fill-input-ice'));
    await tester.ensureVisible(field);
    await tester.enterText(field, 'ice cream');
    await tester.pump();
    expect(draft, contains('question_id'));
    final submit = find.byKey(const Key('photo-multi-fill-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    expect(submitted, {'ice': 'ice cream', 'cup': 'cup'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('letter game uses a real TextField and submits Unicode input',
      (tester) async {
    final item = _item('cafe', 'Café', 0.2);
    final question = BuiltPhotoLetterFillQuestion(
      PhotoLetterFillQuestion(
        id: 'fill-1',
        itemId: item.id,
        expectedAnswer: item.answer,
      ),
    );
    String? submitted;
    String? draft;

    await tester.pumpWidget(
      _app(
        PhotoLetterFillScreen(
          question: question,
          item: item,
          mediaLoader: const _MemoryMediaLoader(),
          onChanged: (value) => draft = value,
          onSubmit: (value) => submitted = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('photo-fill-text-field')),
      ' CAFE\u0301 ',
    );
    await tester.pump();
    expect(draft, contains('CAFE'));

    final submit = find.byKey(const Key('photo-fill-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(submitted, ' CAFE\u0301 ');
  });

  testWidgets('numbered word input keeps focus through composition and edits',
      (tester) async {
    final item = _item('cafe', 'Café', .2);
    final question = BuiltPhotoMultiFillQuestion(PhotoMarkerQuestion(
        id: 'ime', targets: [PhotoMarkerTarget(marker: 1, itemId: item.id)]));
    Map<String, String>? submitted;
    await tester.pumpWidget(_app(PhotoMultiFillScreen(
        question: question,
        items: [item],
        mediaLoader: const _MemoryMediaLoader(),
        onChanged: (_) {},
        onSubmit: (value, _) => submitted = value)));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('photo-multi-fill-input-cafe'));
    await tester.ensureVisible(field);
    await tester.tap(find.byKey(const Key('photo-multi-fill-cafe-0')));
    await tester.pump();
    final input = tester.widget<TextField>(field);
    expect(input.focusNode!.hasFocus, isTrue);
    for (final text in ['c', 'ca', 'caf', 'cafe\u0301']) {
      tester.testTextInput.updateEditingValue(TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
          composing: TextRange(start: 0, end: text.length)));
      await tester.pump();
      expect(input.focusNode!.hasFocus, isTrue);
      expect(input.controller!.text, text);
    }
    await tester.enterText(field, 'café');
    await tester.enterText(field, 'caf'); // Backspace edits the same input.
    await tester.pump();
    expect(
        tester
            .widget<StickerButton>(
                find.byKey(const Key('photo-multi-fill-submit')))
            .onPressed,
        isNull);
    await tester.enterText(field, 'café');
    await tester.pump();
    final submit = find.byKey(const Key('photo-multi-fill-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    expect(submitted, {'cafe': 'café'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese IME opens after attaching and commits whole characters',
      (tester) async {
    final item = _item('apple', '苹果', .2);
    final question = BuiltPhotoMultiFillQuestion(PhotoMarkerQuestion(
        id: 'chinese',
        targets: [PhotoMarkerTarget(marker: 1, itemId: item.id)]));
    final drafts = <String>[];
    Map<String, String>? submitted;
    await tester.pumpWidget(_app(PhotoMultiFillScreen(
      question: question,
      items: [item],
      mediaLoader: const _MemoryMediaLoader(),
      onChanged: drafts.add,
      onSubmit: (value, _) => submitted = value,
    )));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('photo-multi-fill-input-apple'));
    final submit = find.byKey(const Key('photo-multi-fill-submit'));
    await tester.ensureVisible(field);
    tester.testTextInput.log.clear();
    await tester.tap(find.byKey(const Key('photo-multi-fill-apple-0')));
    await tester.pump();
    final calls = tester.testTextInput.log.map((call) => call.method);
    expect(
        calls, containsAllInOrder(['TextInput.setClient', 'TextInput.show']));
    expect(calls.where((call) => call == 'TextInput.show'), hasLength(1));

    Future<void> edit(String text, {int? composingFrom}) async {
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: composingFrom == null
            ? TextRange.empty
            : TextRange(start: composingFrom, end: text.length),
      ));
      await tester.pump();
    }

    await edit('ping guo', composingFrom: 0);
    final input = tester.widget<TextField>(field);
    expect(input.controller!.text, 'ping guo');
    expect(drafts, isEmpty);

    await edit('苹子');
    expect(drafts.single, contains('"苹","子"'));
    await tester.tap(find.byKey(const Key('photo-multi-fill-apple-1')));
    await tester.pump();
    expect(input.controller!.selection,
        const TextSelection(baseOffset: 1, extentOffset: 2));
    await edit('苹guo', composingFrom: 1);
    expect(input.controller!.text, '苹guo');
    expect(drafts, hasLength(1));
    expect(tester.widget<StickerButton>(submit).onPressed, isNull);

    // The IME can preview the selected candidate before committing it.
    await edit('苹果', composingFrom: 1);
    expect(drafts, hasLength(1));
    await edit('苹果');
    expect(drafts.last, contains('"苹","果"'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    expect(submitted, {'apple': '苹果'});
    expect(tester.takeException(), isNull);
  });
}

Widget _app(Widget child) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );

LessonMasteryItem _item(String id, String answer, double x) =>
    LessonMasteryItem(
      id: id,
      photoNoteId: 'photo-1',
      mediaAssetId: 'media-1',
      imageRelativePath: 'capy_scans/photo.jpg',
      imageWidth: 100,
      imageHeight: 100,
      targetId: 'target-$id',
      boundingBox: LessonNormalizedBoundingBox(
        x: x,
        y: 0.1,
        width: 0.2,
        height: 0.2,
      ),
      answer: answer,
      sourceRevision: 'revision-$id',
    );

Future<_MemoryMediaLoader> _solidPhoto(Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(color, BlendMode.src);
  final image = await recorder.endRecording().toImage(100, 100);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return _MemoryMediaLoader(png!.buffer.asUint8List());
}

final class _MemoryMediaLoader implements LibraryMediaLoader {
  const _MemoryMediaLoader([this._photo]);

  final Uint8List? _photo;

  static final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  Future<Uint8List> readBytes(String relativePath) async => _photo ?? _png;

  @override
  Future<int> sizeBytes(String relativePath) async => _png.length;
}
