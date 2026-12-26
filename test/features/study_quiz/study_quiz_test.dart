import 'dart:io';

import 'package:capy_vocab/features/study_quiz/domain/study_quiz.dart';
import 'package:capy_vocab/features/study_quiz/presentation/study_quiz_screen.dart';
import 'package:capy_vocab/shared/share/share_links.dart';
import 'package:capy_vocab/shared/share/share_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mỗi câu có đủ 12 con giáp, mỗi con đúng một lần', () {
    final all = {for (final animal in studyZodiacs) animal.petId};
    expect(all, hasLength(12));
    expect(studyQuestions, hasLength(6));
    for (final question in studyQuestions) {
      final animals = [for (final a in question.answers) ...a.animals];
      expect(animals, hasLength(12));
      expect(animals.toSet(), all, reason: question.title);
    }
    for (final animal in studyZodiacs) {
      expect(all, contains(animal.mateId));
      expect(all, contains(animal.rivalId));
      expect(animal.mateId, isNot(animal.petId));
      expect(animal.rivalId, isNot(animal.petId));
    }
  });

  test('không con giáp nào quá hiếm hay quá dễ ra', () {
    final counts = <String, int>{};
    for (var code = 0; code < 4096; code++) {
      final choices = [for (var i = 0; i < 6; i++) (code >> (i * 2)) & 3];
      final id = studyZodiacFor(choices).petId;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    expect(counts, hasLength(12));
    for (final MapEntry(key: id, value: count) in counts.entries) {
      expect(count / 4096, inInclusiveRange(.04, .16), reason: id);
    }
  });

  test('link chỉ nhận con giáp có thật', () {
    expect(studyZodiacById('pet_horse')!.name, 'Ngọ Phi');
    expect(studyZodiacById('<script>'), isNull);
    expect(studyZodiacById(null), isNull);
  });

  test('link công khai giữ trang sau dấu thăng', () {
    expect(publicLink('/quiz', definedWebUrl: 'https://deery.example/'),
        'https://deery.example/#/quiz');
    // A phone build that does not know the web address shares no broken link.
    expect(publicLink('/quiz', definedWebUrl: ''), isNull);
  });

  for (final size in const [Size(390, 844), Size(1440, 900), Size(320, 568)]) {
    testWidgets('làm đủ 6 câu rồi thấy ảnh kết quả ở ${size.width}',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: true),
            child: StudyQuizScreen(
              isSignedIn: false,
              friend: studyZodiacById('pet_horse'),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('study-quiz-friend')), findsOneWidget);
      final start = find.byKey(const Key('study-quiz-start'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pump();
      // Going back changes an earlier answer.
      await _answer(tester, 1);
      await tester.tap(find.byKey(const Key('study-quiz-back')));
      await tester.pump();
      expect(find.text(studyQuestions.first.title), findsOneWidget);
      for (final choice in [3, 2, 0, 0, 3, 3]) {
        await _answer(tester, choice);
      }
      expect(find.byKey(const Key('study-quiz-card')), findsOneWidget);
      expect(find.text('Học 3 ngày, nghỉ 30 ngày.'), findsOneWidget);
      expect(
          find.text('Tạo tài khoản, nuôi thú cưng miễn phí'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('chỉ gửi ảnh khi người chơi bấm chia sẻ', (tester) async {
    final boundary = GlobalKey();
    final shared = <Uint8List>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            SizedBox(
              height: 300,
              child: SharePicture(
                boundary: boundary,
                child: const ColoredBox(color: Colors.amber),
              ),
            ),
            ShareButtons(
              boundary: boundary,
              fileName: 'x.png',
              text: 'Chào',
              sharer: (png, {required fileName, required text}) async {
                expect(text, 'Chào');
                shared.add(png);
              },
            ),
          ],
        ),
      ),
    );
    expect(shared, isEmpty);
    expect(find.byKey(const Key('share-copy-link')), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('share-picture')));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    expect(shared, hasLength(1));
    final header = ByteData.sublistView(shared.single, 16, 24);
    // The picture is story size, whatever the preview measures.
    expect(header.getUint32(0), 1080);
    expect(header.getUint32(4), 1920);
  });

  test('mọi con giáp trong trắc nghiệm đều có trong cửa hàng', () {
    final shop =
        File('supabase/migrations/20261224170000_add_trend_shop_items.sql')
            .readAsStringSync();
    for (final animal in studyZodiacs) {
      expect(shop, contains("('${animal.petId}', '${animal.name}'"));
    }
  });
}

Future<void> _answer(WidgetTester tester, int choice) async {
  final answer = find.byKey(Key('study-quiz-answer-$choice'));
  await tester.ensureVisible(answer);
  await tester.pump();
  await tester.tap(answer);
  await tester.pump();
}
