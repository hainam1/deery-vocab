import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_version.dart';
import '../../../core/i18n/tr.dart';
import '../../../core/services/supabase_service.dart';

enum FeedbackKind { bug, idea }

class FeedbackException implements Exception {
  const FeedbackException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sends a report to the server, which mails it to the publisher. The
/// publisher's address is kept on the server.
typedef SendFeedback = Future<void> Function(FeedbackKind kind, String message);

const feedbackMinLength = 10;
const feedbackMaxLength = 2000;

final sendFeedbackProvider = Provider<SendFeedback>((ref) {
  return (kind, message) async {
    try {
      await SupabaseService.client.functions.invoke(
        'send-feedback',
        body: {
          'kind': kind.name,
          'message': message.trim(),
          'appVersion': appVersion,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        },
      ).timeout(const Duration(seconds: 20));
    } catch (error) {
      throw FeedbackException(feedbackErrorMessage(error));
    }
  };
});

@visibleForTesting
String feedbackErrorMessage(Object error) =>
    switch (error is FunctionException ? error.status : 0) {
      429 => tr('Hôm nay bạn đã gửi đủ 5 góp ý. Hẹn bạn ngày mai nhé!'),
      401 => tr('Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại rồi gửi nhé.'),
      _ => tr('Chưa gửi được góp ý. Hãy kiểm tra mạng rồi thử lại.'),
    };
