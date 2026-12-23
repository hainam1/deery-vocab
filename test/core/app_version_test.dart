import 'dart:io';

import 'package:capy_vocab/core/constants/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phiên bản hiển thị trong app khớp pubspec.yaml', () {
    final version = RegExp(r'^version:\s*([^+\s]+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1);
    expect(appVersion, version);
  });
}
