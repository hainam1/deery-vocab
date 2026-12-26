/// A backend where Friends, Groups and Chat may run: the exact Staging project
/// or a Supabase stack on this machine. Production opens only in a build made
/// with `--dart-define=SOCIAL_PRODUCTION=true`, which must wait until its social
/// migrations are rolled out. Every other project stays closed.
final class SocialBackend {
  const SocialBackend._(this.projectRef, this.url);

  static const stagingRef = 'nxteaznowkfennxpqjmt';
  static const productionRef = 'vmxonxqxrlkssdzsucrg';

  /// Has the shape of a project ref, so owner-scoped caches accept it.
  static const localRef = 'localdevelopmentonly';

  static const staging =
      SocialBackend._(stagingRef, 'https://$stagingRef.supabase.co');

  static const production =
      SocialBackend._(productionRef, 'https://$productionRef.supabase.co');

  static const _productionOpen = bool.fromEnvironment('SOCIAL_PRODUCTION');

  final String projectRef;
  final String url;

  /// The backend behind a Supabase REST URL, or null when it stays closed.
  static SocialBackend? of(
    String restUrl, {
    bool productionOpen = _productionOpen,
  }) {
    final uri = Uri.tryParse(restUrl);
    if (uri == null) return null;
    if (uri.scheme == 'https' && uri.host == '$stagingRef.supabase.co') {
      return staging;
    }
    if (productionOpen &&
        uri.scheme == 'https' &&
        uri.host == '$productionRef.supabase.co') {
      return production;
    }
    final loopback = uri.host == '127.0.0.1' || uri.host == 'localhost';
    if (uri.scheme == 'http' && loopback) {
      return SocialBackend._(localRef, uri.origin);
    }
    return null;
  }
}
