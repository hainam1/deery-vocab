import 'package:supabase_flutter/supabase_flutter.dart';
import '../i18n/tr.dart';

const _messages = {
  'insufficient_coins': 'Bạn chưa đủ xu vàng.',
  'price_changed': 'Giá vừa thay đổi. Hãy xem lại trước khi mua.',
  'already_owned': 'Bạn đã sở hữu đủ số lượng vật phẩm này.',
  'item_unavailable': 'Vật phẩm này hiện không bán.',
  'item_not_owned': 'Bạn chưa sở hữu vật phẩm này.',
  'friend_required': 'Bạn chỉ có thể thách đấu bạn bè đã kết bạn.',
  'match_already_open': 'Hai bạn đang có một trận chưa kết thúc.',
  'too_many_challenges': 'Bạn có quá nhiều lời thách đấu đang chờ.',
  'match_not_found': 'Không tìm thấy trận đấu này.',
  'match_already_started': 'Trận đấu đã bắt đầu nên không thể hủy.',
  'stake_age_restricted':
      'Cược xu chỉ dành cho người chơi từ 13 tuổi. Hai bạn vẫn có thể đấu vui.',
  'stake_requires_lesson':
      'Hoàn thành ít nhất một bài học có thưởng để mở cược xu.',
  'stake_daily_limit': 'Đã đạt giới hạn 5 ván cược trong 24 giờ.',
  'skill_not_owned': 'Bạn đã hết kỹ năng này.',
  'skill_limit': 'Mỗi trận chỉ dùng tối đa 2 kỹ năng.',
  'skill_already_used': 'Kỹ năng này đã được dùng trong trận.',
  'turn_closed': 'Câu hỏi này đã kết thúc.',
};

/// Whether the server confirmed a rejection, so retrying the same request with
/// the same operation id cannot succeed later.
bool isServerRejection(Object error) =>
    error is PostgrestException && _messages.containsKey(error.message);

String serverErrorMessage(Object error) {
  if (error is PostgrestException) {
    final known = _messages[error.message];
    if (known != null) return tr(known);
    if (error.code == 'PGRST202' || error.code == 'PGRST205') {
      return tr('Máy chủ chưa được cập nhật cho tính năng này.');
    }
  }
  return tr('Chưa kết nối được. Kiểm tra mạng rồi thử lại.');
}
