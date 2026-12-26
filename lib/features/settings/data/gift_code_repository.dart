import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/services/supabase_service.dart';

enum GiftKind { coins, proDays }

class Gift {
  const Gift({required this.kind, required this.amount, this.proUntil});

  final GiftKind kind;

  /// Coins, or days of Pro.
  final int amount;
  final DateTime? proUntil;
}

class GiftCodeException implements Exception {
  const GiftCodeException(this.message);

  final String message;

  @override
  String toString() => message;
}

typedef RedeemGiftCode = Future<Gift> Function(String code);

final redeemGiftCodeProvider = Provider<RedeemGiftCode>((ref) {
  return (code) async {
    final Object? answer;
    try {
      answer = await SupabaseService.client.rpc(
        'redeem_gift_code',
        params: {'p_code': code},
      ).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw GiftCodeException(
        tr('Chưa kiểm tra được mã. Hãy xem lại mạng rồi thử lại.'),
      );
    }
    return parseGiftAnswer(answer);
  };
});

/// Throws a [GiftCodeException] with the reason when the code gave nothing.
Gift parseGiftAnswer(Object? answer) {
  final json = answer is Map ? answer : const {};
  final amount = json['amount'];
  if (json['status'] == 'ok' && amount is int) {
    final until = json['pro_until'];
    return Gift(
      kind: json['kind'] == 'coins' ? GiftKind.coins : GiftKind.proDays,
      amount: amount,
      proUntil: until is String ? DateTime.tryParse(until)?.toLocal() : null,
    );
  }
  throw GiftCodeException(switch (json['status']) {
    'not_found' => tr('Mã này không đúng. Hãy kiểm tra lại từng ký tự.'),
    'already_used' => tr('Bạn đã dùng mã này rồi.'),
    'expired' => tr('Mã này đã hết hạn.'),
    'used_up' => tr('Mã này đã hết lượt nhận.'),
    'email_required' =>
      tr('Hãy thêm và xác nhận email cho tài khoản trước khi nhận quà.'),
    'too_many_tries' =>
      tr('Bạn nhập sai nhiều lần quá. Hãy thử lại sau 1 giờ.'),
    _ => tr('Chưa kiểm tra được mã. Hãy xem lại mạng rồi thử lại.'),
  });
}
