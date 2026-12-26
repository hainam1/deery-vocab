import 'package:capy_vocab/core/services/supabase_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('link mang sẵn phiên đăng nhập bị bỏ qua', () {
    for (final link in [
      'https://deery.test/#access_token=a&refresh_token=b&token_type=bearer',
      'https://deery.test/?access_token=a&refresh_token=b',
      'https://deery.test/?code=x#access_token=a',
      'https://deery.test/?code=x&refresh_token=b',
      'capyvocab://login-callback#access_token=a&refresh_token=b',
      'capyvocab://reset-password?access_token=a&type=recovery',
    ]) {
      expect(isTrustedAuthLink(Uri.parse(link)), isFalse, reason: link);
    }
  });

  test('link do chính app khởi tạo và link báo lỗi vẫn được nhận', () {
    for (final link in [
      'https://deery.test/?code=one-time',
      'capyvocab://login-callback?code=one-time',
      'capyvocab://reset-password?code=one-time',
      'https://deery.test/?error=access_denied&error_code=otp_expired',
      'capyvocab://login-callback#error_description=expired',
    ]) {
      expect(isTrustedAuthLink(Uri.parse(link)), isTrue, reason: link);
    }
  });

  test('mã lớp và link thách đấu không bị hiểu là đăng nhập', () {
    for (final link in [
      'https://deery.test/#/class?code=ABCD2345',
      'https://deery.test/#/c/ABCD2345',
      'https://deery.test/#/home',
    ]) {
      expect(isTrustedAuthLink(Uri.parse(link)), isFalse, reason: link);
    }
  });

  test('link hỏng mã hóa bị bỏ qua, không gây lỗi', () {
    for (final link in [
      'capyvocab://login-callback?code=%E0%A4',
      'capyvocab://login-callback#code=%E0%A4',
    ]) {
      expect(isTrustedAuthLink(Uri.parse(link)), isFalse, reason: link);
    }
  });
}
