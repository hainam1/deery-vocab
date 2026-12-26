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
  'match_already_open:your_turn':
      'Bạn đang ở trong một trận khác. Vào đấu tiếp hoặc rời trận đó rồi mời lại nhé.',
  'match_already_open:invite_received':
      'Bạn ấy đang mời bạn và chờ trong phòng. Vào đấu luôn nhé!',
  'friend_busy': 'Bạn ấy đang đấu một trận khác. Đợi chút rồi mời lại nhé.',
  'too_many_challenges':
      'Bạn đã mời bạn này nhiều lần rồi. Đợi vài phút rồi mời lại nhé.',
  'emote_closed': 'Trận đấu đã kết thúc lâu rồi.',
  'match_not_found': 'Không tìm thấy trận đấu này.',
  'match_already_started': 'Trận đấu đã bắt đầu nên không thể hủy.',
  'stake_age_restricted':
      'Cược xu chỉ dành cho người chơi từ 13 tuổi. Hai bạn vẫn có thể đấu vui.',
  'stake_requires_lesson':
      'Hoàn thành ít nhất một bài học có thưởng để mở cược xu.',
  'stake_daily_limit': 'Đã đạt giới hạn 5 ván cược trong 24 giờ.',
  'skill_not_owned': 'Bạn đã hết kỹ năng này.',
  'skill_limit': 'Mỗi trận chỉ dùng tối đa 2 kỹ năng.',
  'skill_unavailable': 'Kỹ năng này không dùng được ở trò này.',
  'skill_already_used': 'Kỹ năng này đã được dùng trong trận.',
  'game_not_in_language':
      'Trò này cần bảng chữ cái nên chưa có cho ngôn ngữ đã chọn.',
  'turn_closed': 'Câu hỏi này đã kết thúc.',
  'challenge_not_found': 'Không tìm thấy thử thách này.',
  'challenge_expired': 'Link này đã hết hạn sau 7 ngày.',
  'challenge_not_ready': 'Chủ link chưa chơi xong. Quay lại sau nhé!',
  'challenge_full': 'Link này đã đủ 300 lượt chơi.',
  'challenge_daily_limit': 'Mỗi ngày tạo tối đa 10 link. Mai quay lại nhé!',
  'challenge_already_played': 'Tài khoản này đã có điểm ở link này.',
  'invalid_name': 'Tên chỉ gồm chữ và số, tối đa 16 ký tự.',
  'duo_exists': 'Mỗi người chỉ nuôi chung một bé cùng lúc.',
  'duo_friend_busy': 'Bạn ấy đang nuôi chung với người khác rồi.',
  'duo_not_found': 'Lời mời này không còn nữa.',
  'invalid_word': 'Từ này không dùng được. Hãy viết ngắn gọn, không ký tự lạ.',
  'photo_missing': 'Ảnh chưa tải lên xong. Vui lòng thử lại.',
  'hunt_posted_today': 'Hôm nay bạn đã đăng ảnh rồi.',
  'post_missing': 'Ảnh này không còn nữa.',
  'invalid_class_name': 'Tên lớp hoặc tên trường không hợp lệ.',
  'class_exists': 'Bạn đang ở trong một lớp rồi.',
  'class_not_found': 'Không tìm thấy lớp với mã này.',
  'class_not_competing': 'Lớp này chưa vào Đại chiến lớp.',
  'already_group_member': 'Bạn đã ở trong lớp này rồi.',
  'already_group_owner': 'Đây là lớp của bạn.',
  'verified_teacher_required': 'Tài khoản này đang bị tạm khóa quyền tạo lớp.',
  'class_full': 'Lớp này đã đủ 60 người.',
  'class_owner_required': 'Chỉ chủ lớp làm được việc này.',
  'invalid_month': 'Chỉ xem được 12 tháng gần đây.',
  'egg_not_ready': 'Trứng chưa nở được. Cùng học thêm nhé.',
  'duo_nudged_today': 'Hôm nay bạn đã gọi bạn ấy rồi.',
  'reward_not_ready': 'Phần quà này chưa sẵn sàng.',
  'avatar_locked': 'Bạn chưa có avatar này.',
  'stake_pair_limit':
      'Hai bạn đã cược 3 trận trong 7 ngày. Vẫn có thể đấu vui không cược.',
  'quest_not_ready': 'Nhiệm vụ này chưa hoàn thành.',
  'quest_locked': 'Hãy hoàn thành chương trước để mở nhiệm vụ này.',
  'quest_expired': 'Nhiệm vụ này đã hết hạn. Danh sách mới đã sẵn sàng.',
};

/// Whether the server confirmed a rejection, so retrying the same request with
/// the same operation id cannot succeed later.
bool isServerRejection(Object error) =>
    error is PostgrestException && _messages.containsKey(error.message);

String serverErrorMessage(Object error) {
  if (error is PostgrestException) {
    // Some rejections say in the details what the player can do about them.
    final known = _messages['${error.message}:${error.details}'] ??
        _messages[error.message];
    if (known != null) return tr(known);
    if (error.code == 'PGRST202' || error.code == 'PGRST205') {
      return tr('Máy chủ chưa được cập nhật cho tính năng này.');
    }
  }
  return tr('Chưa kết nối được. Kiểm tra mạng rồi thử lại.');
}
