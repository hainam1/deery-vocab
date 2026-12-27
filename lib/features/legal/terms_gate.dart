import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import 'legal_links.dart';

/// The date of the terms and privacy policy in web/terms.html. Changing it asks
/// every account to agree again.
const termsVersion = '2026-12-27';

abstract interface class TermsGateway {
  Future<bool> hasAccepted(String version);
  Future<void> accept(String version);
}

class SupabaseTermsGateway implements TermsGateway {
  const SupabaseTermsGateway(this._client);

  final SupabaseClient Function() _client;

  @override
  Future<bool> hasAccepted(String version) async =>
      await _client()
          .rpc('has_accepted_terms', params: {'p_version': version}) ==
      true;

  @override
  Future<void> accept(String version) =>
      _client().rpc('accept_terms', params: {'p_version': version});
}

/// Covers the app until the signed-in account has agreed to the terms.
///
/// An account that cannot be checked, for example without a network, is let
/// through and asked the next time.
class TermsGate extends StatefulWidget {
  const TermsGate({
    required this.currentUserId,
    required this.userIds,
    required this.gateway,
    required this.onSignOut,
    required this.child,
    super.key,
  });

  final String? Function() currentUserId;
  final Stream<String?> userIds;
  final TermsGateway gateway;
  final VoidCallback onSignOut;
  final Widget child;

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  StreamSubscription<String?>? _subscription;
  String? _userId;
  bool _mustAsk = false;
  bool _agreed = false;
  bool _saving = false;
  bool _failed = false;

  String get _key => 'terms_accepted_$_userId';

  @override
  void initState() {
    super.initState();
    _subscription = widget.userIds.listen(_check);
    _check(widget.currentUserId());
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _check(String? userId) async {
    if (userId == _userId) return;
    setState(() {
      _userId = userId;
      _mustAsk = _agreed = _saving = _failed = false;
    });
    if (userId == null) return;
    try {
      final store = await SharedPreferences.getInstance();
      if (store.getString('terms_accepted_$userId') == termsVersion) return;
      final accepted = await widget.gateway.hasAccepted(termsVersion);
      if (!mounted || _userId != userId) return;
      if (accepted) {
        await store.setString('terms_accepted_$userId', termsVersion);
      } else {
        setState(() => _mustAsk = true);
      }
    } catch (error) {
      debugPrint('Terms check failed: $error');
    }
  }

  Future<void> _accept() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.gateway.accept(termsVersion);
      final store = await SharedPreferences.getInstance();
      await store.setString(_key, termsVersion);
      if (mounted) setState(() => _mustAsk = _saving = false);
    } catch (error) {
      debugPrint('Terms acceptance failed: $error');
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: _mustAsk,
          child: ExcludeSemantics(excluding: _mustAsk, child: widget.child),
        ),
        if (_mustAsk) _buildQuestion(),
      ],
    );
  }

  Widget _buildQuestion() {
    return Material(
      key: const Key('terms-gate'),
      color: AppColors.softWhite,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('Trước khi tiếp tục'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('Đọc điều khoản và cách chúng tôi dùng dữ liệu của bạn.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const LegalLinks(),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    key: const Key('terms-checkbox'),
                    value: _agreed,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _agreed = value == true),
                    title: Text(tr(
                        'Tôi đồng ý với điều khoản và chính sách quyền riêng tư. Nếu chưa đủ tuổi thành niên, cha mẹ hoặc người giám hộ của tôi đã đồng ý.')),
                  ),
                  if (_failed)
                    Text(
                      tr('Chưa lưu được. Kiểm tra mạng rồi thử lại.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.coral),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('terms-accept'),
                    onPressed: _agreed && !_saving ? _accept : null,
                    child: Text(tr('Đồng ý và tiếp tục')),
                  ),
                  TextButton(
                    onPressed: widget.onSignOut,
                    child: Text(tr('Đăng xuất')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
