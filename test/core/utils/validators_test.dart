import 'package:capy_vocab/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts the addresses people really have', () {
    for (final email in [
      'ban@example.com',
      'ten+hoc@gmail.com',
      "o'neil@mail.example.co.uk",
      'a.b-c_d@sub-domain.example.vn',
    ]) {
      expect(Validators.isEmail(email), isTrue, reason: email);
    }
  });

  test('catches typing slips', () {
    for (final email in [
      '',
      'ban',
      'ban@example',
      'ban@example.',
      'ban@.com',
      'ban@@example.com',
      'ban example@example.com',
      '@example.com',
    ]) {
      expect(Validators.isEmail(email), isFalse, reason: email);
    }
  });
}
