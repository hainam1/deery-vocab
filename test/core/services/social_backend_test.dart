import 'package:capy_vocab/core/services/social_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exact Staging opens over https only', () {
    final backend = SocialBackend.of(
        'https://${SocialBackend.stagingRef}.supabase.co/rest/v1');
    expect(backend?.projectRef, SocialBackend.stagingRef);
    expect(backend?.url, 'https://${SocialBackend.stagingRef}.supabase.co');
    expect(
      SocialBackend.of(
          'http://${SocialBackend.stagingRef}.supabase.co/rest/v1'),
      isNull,
    );
  });

  test('a stack on this machine opens at its own port', () {
    for (final origin in ['http://127.0.0.1:57421', 'http://localhost:54321']) {
      final backend = SocialBackend.of('$origin/rest/v1');
      expect(backend?.projectRef, SocialBackend.localRef);
      expect(backend?.url, origin);
    }
  });

  test('Production opens over https only in a build made for it', () {
    const url = 'https://${SocialBackend.productionRef}.supabase.co';
    final backend = SocialBackend.of('$url/rest/v1', productionOpen: true);
    expect(backend?.projectRef, SocialBackend.productionRef);
    expect(backend?.url, url);
    for (final other in [
      'http://${SocialBackend.productionRef}.supabase.co/rest/v1',
      'https://${SocialBackend.productionRef}.supabase.co.example.com/rest/v1',
      'https://abcdefghijklmnopqrst.supabase.co/rest/v1',
    ]) {
      expect(SocialBackend.of(other, productionOpen: true), isNull,
          reason: other);
    }
  });

  test('Production and lookalike hosts stay closed by default', () {
    for (final url in [
      'https://vmxonxqxrlkssdzsucrg.supabase.co/rest/v1',
      'https://${SocialBackend.stagingRef}.supabase.co.example.com/rest/v1',
      'http://127.0.0.1.example.com/rest/v1',
      'http://192.168.1.10:54321/rest/v1',
      '',
    ]) {
      expect(SocialBackend.of(url), isNull, reason: url);
    }
  });
}
