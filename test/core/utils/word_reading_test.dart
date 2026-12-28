import 'package:capy_vocab/core/utils/word_reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tách phiên âm và số nhiều', () {
    expect(splitReading('/ʃtuːl/ · Pl. die Stühle', word: 'der Stuhl'),
        (reading: '/ʃtuːl/', plural: 'die Stühle'));
    expect(splitReading('/stul/ (giống đực) · Pl. стулья', word: 'стул'),
        (reading: '/stul/ (giống đực)', plural: 'стулья'));
    expect(splitReading(' · Pl. sillas', word: 'la silla'),
        (reading: null, plural: 'sillas'));
  });

  test('các ngôn ngữ cần học số nhiều vẫn hiện', () {
    for (final (word, plural) in [
      ('der Stuhl', 'die Stühle'),
      ('Stuhl', 'die Stühle'),
      ('une chaise', 'des chaises'),
      ('el agua', 'aguas'),
      ("un'arancia", 'arance'),
      ('uno specchio', 'specchi'),
      ('a cadeira', 'cadeiras'),
      ('O óculos', 'óculos'),
      ('стул', 'стулья'),
    ]) {
      expect(splitReading('/x/ · Pl. $plural', word: word).plural, plural,
          reason: word);
    }
  });

  test('tiếng Anh không hiện số nhiều, kể cả ảnh đã lưu trước đây', () {
    for (final (word, plural) in [
      ('chair', 'chairs'),
      ('knife', 'knives'),
      ('apple', 'apples'),
      ('oven', 'ovens'),
      ('lamp', 'lamps'),
      ('Uniform', 'uniforms'),
      ('dessert', 'desserts'),
    ]) {
      expect(readingLines('/x/ · Pl. $plural', word: word), ['/x/'],
          reason: word);
    }
    expect(showsPlural('en'), isFalse);
    expect(showsPlural('de'), isTrue);
  });

  test('ảnh cũ và từ không có số nhiều giữ nguyên phiên âm', () {
    expect(splitReading('いす (isu)', word: '椅子'),
        (reading: 'いす (isu)', plural: null));
    expect(splitReading('', word: ''), (reading: null, plural: null));
    expect(splitReading(null, word: ''), (reading: null, plural: null));
    expect(readingLines(null, word: ''), isEmpty);
  });

  test('mỗi dạng một dòng', () {
    expect(readingLines('/ʃtuːl/ · Pl. die Stühle', word: 'der Stuhl'),
        ['/ʃtuːl/', 'Số nhiều: die Stühle']);
  });
}
