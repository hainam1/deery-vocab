import '../../../core/i18n/tr.dart';
import '../../onboarding/domain/entities/language_country_option.dart';
import '../../solo_arena/domain/arena_models.dart';

/// Names for the codes stored on the server. An unknown code shows as it is,
/// so a new one is never hidden.
String coinKindLabel(String kind) => switch (kind) {
      'opening' => tr('Xu ban đầu'),
      'lesson_reward' => tr('Thưởng bài học'),
      'streak_milestone' => tr('Mốc chuỗi ngày'),
      'shop_purchase' => tr('Mua ở cửa hàng'),
      'arena_stake' => tr('Đặt cược đấu trường'),
      'arena_refund' => tr('Hoàn cược đấu trường'),
      'arena_payout' => tr('Thắng cược đấu trường'),
      'adjustment' => tr('Điều chỉnh'),
      'quest_reward' => tr('Thưởng nhiệm vụ'),
      'social_reward' => tr('Thưởng chơi cùng bạn'),
      'gift_code' => tr('Quà tặng'),
      _ => kind,
    };

String platformLabel(String platform) => switch (platform) {
      'web' => 'Web',
      'android' => 'Android',
      'ios' => 'iPhone, iPad',
      'other' => tr('Khác'),
      _ => platform,
    };

String gameLabel(String game) =>
    tr(ArenaGame.values.asNameMap()[game]?.label ?? game);

String learningLanguageLabel(String code) => tr(
      kLanguageCountries
              .where((option) => option.languageCode == code)
              .firstOrNull
              ?.languageName ??
          code,
    );

String featureLabel(String feature) => switch (feature) {
      'scan' => tr('Quét ảnh'),
      'lesson' => tr('Bài học'),
      'chat' => tr('Trò chuyện'),
      'arena' => tr('Đấu trường'),
      'quest' => tr('Hành trình'),
      'shop' => tr('Cửa hàng'),
      'hunt' => tr('Săn từ mỗi ngày'),
      'challenge' => tr('Link thách đấu'),
      'duo' => tr('Nuôi chung'),
      'joined' => tr('Đăng ký'),
      'onboarded' => tr('Xong phần làm quen'),
      'scanned' => tr('Quét được ảnh đầu tiên'),
      'learned' => tr('Xong bài học đầu tiên'),
      'returned' => tr('Quay lại vào ngày khác'),
      _ => feature,
    };

String signInLabel(String provider) => switch (provider) {
      'email' => 'Email',
      'google' => 'Google',
      'facebook' => 'Facebook',
      _ => provider,
    };

String actionLabel(String action) => switch (action) {
      'gift_code_new' => tr('Tạo mã quà'),
      'gift_code_state' => tr('Bật hoặc dừng mã quà'),
      'announcement_new' => tr('Gửi tin cho mọi người'),
      'announcement_state' => tr('Bật hoặc dừng tin'),
      'reward' => tr('Tặng quà người dùng'),
      'content' => tr('Ẩn hoặc hiện nội dung'),
      'feedback' => tr('Xử lý góp ý'),
      'app_error' => tr('Đánh dấu lỗi ứng dụng'),
      _ => action,
    };
