import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/services/server_error_message.dart';
import '../../../core/services/supabase_service.dart';
import '../../language_profile/presentation/language_profile_provider.dart';

/// Calls one admin function. The server checks the account on every call; what
/// the app shows or hides is only for convenience.
typedef AdminCall = Future<Object?> Function(
  String name, [
  Map<String, Object?> params,
]);

final adminCallProvider = Provider<AdminCall>(
  (ref) => (name, [params = const {}]) => SupabaseService.client
      .rpc(name, params: params)
      .timeout(const Duration(seconds: 25)),
);

/// Whether this account may open the admin pages. A problem is not a no: the
/// admin screen then offers to ask again.
final isAdminProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(currentLanguageProfileUserIdProvider) == null) return false;
  return await ref.watch(adminCallProvider)('admin_me') == true;
});

/// One reading of an admin page: a function and its parameters.
@immutable
class AdminQuery {
  const AdminQuery(this.name, [this.params = const {}]);

  final String name;
  final Map<String, Object?> params;

  String get _key => '$name ${jsonEncode(params)}';

  @override
  bool operator ==(Object other) => other is AdminQuery && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

final adminDataProvider =
    FutureProvider.autoDispose.family<AdminJson, AdminQuery>(
  (ref, query) async =>
      AdminJson(await ref.watch(adminCallProvider)(query.name, query.params)),
);

/// The photo of a reported post, which only an admin may download.
final adminHuntPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, path) =>
        SupabaseService.client.storage.from('daily_hunt').download(path));

/// Reads server answers without trusting their shape: anything missing or of
/// another type is zero, empty or null.
extension type const AdminJson(Object? raw) {
  AdminJson operator [](String key) {
    final value = raw;
    return AdminJson(value is Map ? value[key] : null);
  }

  num? get maybeNumber {
    final value = raw;
    return value is num
        ? value
        : value is String
            ? num.tryParse(value)
            : null;
  }

  num get number => maybeNumber ?? 0;
  int get count => number.round();
  bool get isTrue => raw == true;

  String get text => raw == null ? '' : '$raw';

  DateTime? get time {
    final value = raw;
    return value is String ? DateTime.tryParse(value) : null;
  }

  List<AdminJson> get list {
    final value = raw;
    return value is List ? [for (final item in value) AdminJson(item)] : [];
  }
}

String adminErrorMessage(Object error) {
  if (error is PostgrestException) {
    switch (error.message) {
      case 'admin_required':
        return tr('Tài khoản này không có quyền quản trị.');
      case 'user_not_found':
        return tr('Không tìm thấy người dùng này.');
      case 'code_taken':
        return tr('Mã này đã có rồi. Hãy chọn mã khác.');
      case 'invalid_code':
        return tr('Mã dài 4–24 ký tự, chỉ gồm chữ không dấu và số.');
      case 'invalid_count':
        return tr('Mỗi lần tạo từ 1 đến 200 mã.');
      case 'invalid_expiry':
        return tr('Ngày hết hạn phải ở phía sau hôm nay.');
      case 'invalid_period':
        return tr('Tin phải kết thúc sau hôm nay và kéo dài tối đa 90 ngày.');
      case 'invalid_announcement':
        return tr('Tiêu đề hoặc nội dung chưa hợp lệ.');
      case 'reward_already_sent':
        return tr(
          'Món quà trước đã được gửi rồi. Hãy đóng ô này và xem lại Nhật ký trước khi tặng thêm.',
        );
      case 'invalid_reward':
        return tr('Phần quà không hợp lệ: tối đa 100.000 xu hoặc 366 ngày.');
    }
  }
  return serverErrorMessage(error);
}
