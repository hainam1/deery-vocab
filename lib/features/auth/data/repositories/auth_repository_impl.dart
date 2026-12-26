import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../domain/repositories/auth_repository.dart';

String? defaultEmailRedirectTo(Uri baseUri) {
  if (baseUri.scheme != 'http' && baseUri.scheme != 'https') return null;
  return baseUri.origin;
}

class AuthRepositoryImpl implements AuthRepository {
  static const mobileLoginRedirectUrl = 'capyvocab://login-callback/';
  static const mobileResetRedirectUrl = 'capyvocab://reset-password/';

  final SupabaseClient _supabaseClient;
  final String _emailRedirectTo;
  final String _passwordResetRedirectTo;

  AuthRepositoryImpl({
    SupabaseClient? supabaseClient,
    String? emailRedirectTo,
    String? passwordResetRedirectTo,
  })  : _supabaseClient = supabaseClient ?? SupabaseService.client,
        _emailRedirectTo = emailRedirectTo ??
            (kIsWeb ? Uri.base.origin : mobileLoginRedirectUrl),
        _passwordResetRedirectTo = passwordResetRedirectTo ??
            (kIsWeb
                ? '${Uri.base.origin}/reset-password'
                : mobileResetRedirectUrl);

  @override
  Stream<User?> get authStateChanges {
    return _supabaseClient.auth.onAuthStateChange.map(
      (data) => data.session?.user,
    );
  }

  @override
  User? get currentUser => _supabaseClient.auth.currentUser;

  @override
  Future<AuthResponse> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _supabaseClient.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<AuthResponse> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final response = await _supabaseClient.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: _emailRedirectTo,
        data: {'display_name': displayName},
      );

      if (response.user?.identities?.isEmpty == true) {
        throw const AuthException(
          'Email already registered.',
          code: 'user_already_exists',
        );
      }

      return response;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<bool> signInWithOAuth(OAuthProvider provider) async {
    // Opening a provider the server does not offer would leave the person on a
    // raw error page outside the app.
    if (!await _offersProvider(provider)) {
      throw const AuthException(
        'Unsupported provider: provider is not enabled',
        code: 'provider_disabled',
      );
    }
    return _supabaseClient.auth.signInWithOAuth(
      provider,
      redirectTo: _emailRedirectTo,
      queryParams: provider == OAuthProvider.google
          ? const {'prompt': 'select_account'}
          : null,
    );
  }

  Future<bool> _offersProvider(OAuthProvider provider) async {
    final response = await http
        .get(
          Uri.parse(_supabaseClient.rest.url).resolve('/auth/v1/settings'),
          headers: _supabaseClient.auth.headers,
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw AuthException(
        'Auth settings unavailable',
        statusCode: '${response.statusCode}',
      );
    }
    final settings = jsonDecode(response.body);
    final external = settings is Map ? settings['external'] : null;
    return external is Map && external[provider.name] == true;
  }

  @override
  Future<void> signOut() async {
    await _supabaseClient.auth.signOut();
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _supabaseClient.auth.resetPasswordForEmail(
      email,
      redirectTo: _passwordResetRedirectTo,
    );
  }

  @override
  Future<void> updatePassword(String password) async {
    await _supabaseClient.auth.updateUser(
      UserAttributes(password: password),
    );
  }
}
