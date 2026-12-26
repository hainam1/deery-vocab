import 'package:capy_vocab/core/utils/word_reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tách phiên âm và số nhiều', () {
    expect(splitReading('/ʃtuːl/ · Pl. die Stühle'),
        (reading: '/ʃtuːl/', plural: 'die Stühle'));
    expect(splitReading('/stul/ (giống đực) · Pl. стулья'),
        (reading: '/stul/ (giống đực)', plural: 'стулья'));
    expect(splitReading(' · Pl. chairs'), (reading: null, plural: 'chairs'));
  });

  test('ảnh cũ và từ không có số nhiều giữ nguyên phiên âm', () {
    expect(splitReading('いす (isu)'), (reading: 'いす (isu)', plural: null));
    expect(splitReading(''), (reading: null, plural: null));
    expect(splitReading(null), (reading: null, plural: null));
    expect(readingLines(null), isEmpty);
  });

  test('mỗi dạng một dòng', () {
    expect(readingLines('/ʃtuːl/ · Pl. die Stühle'),
        ['/ʃtuːl/', 'Số nhiều: die Stühle']);
  });
}
