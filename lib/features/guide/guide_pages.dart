import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';

/// One feature: what it is called on the page and what it does.
typedef GuideItem = ({IconData icon, Color color, String title, String text});

/// The pages of the guide, in the order of the menu.
enum GuidePage {
  home,
  library,
  shop,
  friends,
  settings;

  static GuidePage byName(String? name) => values.asNameMap()[name] ?? home;

  /// The same name as in the menu.
  String get label => switch (this) {
        home => tr('Trang chủ'),
        library => tr('Thư viện'),
        shop => tr('Cửa hàng'),
        friends => tr('Bạn bè'),
        settings => tr('Cài đặt'),
      };

  String get summary => switch (this) {
        home => tr(
            'Nơi bắt đầu mỗi ngày: chụp ảnh, học từ trong ảnh và nhận xu vàng.'),
        library => tr('Mọi ảnh đã quét và từ vựng của bạn nằm ở đây.'),
        shop => tr('Dùng xu vàng để chăm chút thú cưng và đổi cảnh.'),
        friends => tr('Kết bạn, trò chuyện và cùng nhau học.'),
        settings =>
          tr('Chỉnh ngôn ngữ, nhắc học và dữ liệu. Mở bằng nút bánh răng.'),
      };

  List<GuideItem> get items => switch (this) {
        home => [
            (
              icon: Icons.photo_camera_rounded,
              color: AppColors.duoOrange,
              title: tr('Quét ảnh'),
              text: tr(
                  'Bấm nút máy ảnh màu cam, chụp hoặc tải ảnh lên. Deery tìm đồ vật trong ảnh và cho bạn từ vựng, phiên âm, nghĩa.'),
            ),
            (
              icon: Icons.task_alt_rounded,
              color: AppColors.lime,
              title: tr('Nhiệm vụ hôm nay'),
              text: tr(
                  'Quét đủ số từ mục tiêu trong ngày để mở bài học. Học xong cả bài thì nhận xu vàng.'),
            ),
            (
              icon: Icons.local_fire_department_rounded,
              color: AppColors.coral,
              title: tr('Chuỗi ngày học'),
              text: tr(
                  'Bấm "Thắp lửa" hoặc học xong bài mỗi ngày để giữ chuỗi không bị ngắt.'),
            ),
            (
              icon: Icons.inventory_2_rounded,
              color: AppColors.yellow,
              title: tr('Rương hằng ngày'),
              text: tr(
                  'Làm các nhiệm vụ nhỏ rồi mở rương nhận xu. Trong đó còn có Hành trình và Thành tựu.'),
            ),
            (
              icon: Icons.map_rounded,
              color: AppColors.mint,
              title: tr('Bản đồ học tập'),
              text: tr(
                  'Mỗi chặng là một ngày. Chạm vào một ngày để học hoặc xem lại bài của ngày đó.'),
            ),
            (
              icon: Icons.style_rounded,
              color: AppColors.blue,
              title: tr('Góc vui'),
              text: tr(
                  'Ôn bằng Flashcard, săn từ mỗi ngày, thách đấu bằng link, nuôi chung thú cưng và nhiều trò khác.'),
            ),
            (
              icon: Icons.sports_esports_rounded,
              color: AppColors.lavender,
              title: tr('Đấu trường'),
              text: tr(
                  'Thi từ vựng với máy để luyện tập, hoặc thách đấu bạn bè và cược xu.'),
            ),
            (
              icon: Icons.volume_up_rounded,
              color: AppColors.pink,
              title: tr('Âm thanh khung cảnh'),
              text: tr(
                  'Chạm vào cái loa ở góc khung cảnh hoặc bản đồ để bật, chạm lần nữa để tắt.'),
            ),
          ],
        library => [
            (
              icon: Icons.photo_library_rounded,
              color: AppColors.blue,
              title: tr('Ảnh'),
              text: tr(
                  'Chạm vào ảnh để xem lại từ, nghe phát âm và ôn bằng Điền chữ hoặc Flashcard. Có thể lọc theo ngày.'),
            ),
            (
              icon: Icons.folder_rounded,
              color: AppColors.yellow,
              title: tr('Album của bạn'),
              text: tr(
                  'Gom ảnh theo chủ đề, ví dụ đồ ăn hay trường học. Một album có tên và biểu tượng riêng.'),
            ),
            (
              icon: Icons.menu_book_rounded,
              color: AppColors.mint,
              title: tr('Từ của tôi'),
              text: tr(
                  'Tất cả từ bạn đã quét trong một danh sách. Tìm từ, sắp xếp và chơi trò ôn tập. Mục này hiện khi bạn đã có từ.'),
            ),
            (
              icon: Icons.ios_share_rounded,
              color: AppColors.lavender,
              title: tr('Làm thẻ khoe bạn bè'),
              text: tr('Mở một ảnh rồi biến ảnh và từ vựng thành thẻ đẹp.'),
            ),
            (
              icon: Icons.delete_rounded,
              color: AppColors.coral,
              title: tr('Ảnh đã xóa'),
              text: tr(
                  'Ảnh đã xóa được giữ 30 ngày. Trong thời gian đó bạn có thể khôi phục.'),
            ),
          ],
        shop => [
            (
              icon: Icons.monetization_on_rounded,
              color: AppColors.yellow,
              title: tr('Xu vàng'),
              text: tr(
                  'Nhận xu từ bài học và nhiệm vụ. Chạm vào số xu ở góc trên để xem lịch sử xu.'),
            ),
            (
              icon: Icons.touch_app_rounded,
              color: AppColors.mint,
              title: tr('Thử trước khi mua'),
              text: tr(
                  'Chạm vào một món để xem ngay trên thú cưng. Ưng thì mua, rồi bấm dùng.'),
            ),
            (
              icon: Icons.pets_rounded,
              color: AppColors.duoOrange,
              title: tr('Thú cưng và phụ kiện'),
              text: tr(
                  'Đổi thú cưng, mặc đồ, thêm bạn nhỏ và hiệu ứng. Chúng cũng hiện ở Trang chủ.'),
            ),
            (
              icon: Icons.landscape_rounded,
              color: AppColors.blue,
              title: tr('Bối cảnh và bản đồ'),
              text: tr(
                  'Bối cảnh nằm sau thú cưng. Bản đồ là đường học tập ở Trang chủ. Chạm vào cái loa để nghe thử âm thanh.'),
            ),
            (
              icon: Icons.bolt_rounded,
              color: AppColors.lavender,
              title: tr('Kỹ năng'),
              text: tr(
                  'Trợ giúp dùng trong Đấu trường, ví dụ thêm giờ hoặc xóa hai đáp án sai. Mỗi lần dùng hết một cái.'),
            ),
            (
              icon: Icons.collections_bookmark_rounded,
              color: AppColors.pink,
              title: tr('Bộ sưu tập'),
              text: tr('Có đủ các món trong một bộ để nhận thưởng.'),
            ),
          ],
        friends => [
            (
              icon: Icons.person_add_alt_1_rounded,
              color: AppColors.yellow,
              title: tr('Thêm bạn'),
              text: tr(
                  'Tìm theo tên hoặc tên đăng nhập rồi gửi lời mời. Lời mời gửi cho bạn cũng hiện ở trang này.'),
            ),
            (
              icon: Icons.chat_bubble_rounded,
              color: AppColors.blue,
              title: tr('Trò chuyện'),
              text: tr(
                  'Chạm vào một người bạn để nhắn tin. Trong lúc nhắn bạn có thể dịch và sửa câu cho nhau.'),
            ),
            (
              icon: Icons.emoji_events_rounded,
              color: AppColors.duoOrange,
              title: tr('Bảng xếp hạng'),
              text: tr(
                  'So xu vàng với bạn bè theo hôm nay, tuần này, tháng này hoặc tổng.'),
            ),
            (
              icon: Icons.school_rounded,
              color: AppColors.mint,
              title: tr('Lớp học'),
              text: tr(
                  'Vào lớp hoặc nhóm để nhận bài tập, học chung và trò chuyện cùng mọi người.'),
            ),
          ],
        settings => [
            (
              icon: Icons.face_rounded,
              color: AppColors.duoOrange,
              title: tr('Ảnh đại diện và tài khoản'),
              text: tr(
                  'Chạm vào ảnh để đổi ảnh đại diện. Thông tin liên hệ nằm ngay bên dưới.'),
            ),
            (
              icon: Icons.translate_rounded,
              color: AppColors.yellow,
              title: tr('Ngôn ngữ giao diện'),
              text: tr('Đổi chữ trong app sang tiếng Việt hoặc tiếng Anh.'),
            ),
            (
              icon: Icons.language_rounded,
              color: AppColors.blue,
              title: tr('Ngôn ngữ giao tiếp và học'),
              text: tr(
                  'Chọn ngôn ngữ muốn học và trình độ. Ảnh quét sau đó sẽ dùng ngôn ngữ này.'),
            ),
            (
              icon: Icons.notifications_active_rounded,
              color: AppColors.coral,
              title: tr('Nhắc học'),
              text: tr('Chọn giờ để Deery nhắc bạn học mỗi ngày.'),
            ),
            (
              icon: Icons.card_giftcard_rounded,
              color: AppColors.pink,
              title: tr('Nhập mã quà'),
              text: tr('Có mã từ Deery thì nhập ở đây để nhận xu hoặc Pro.'),
            ),
            (
              icon: Icons.cloud_upload_rounded,
              color: AppColors.mint,
              title: tr('Đồng bộ ảnh'),
              text: tr(
                  'Bật để xem ảnh và từ vựng trên mọi thiết bị bạn đăng nhập.'),
            ),
            (
              icon: Icons.mail_rounded,
              color: AppColors.lavender,
              title: tr('Góp ý và báo lỗi'),
              text: tr('Gặp lỗi hoặc có ý tưởng thì viết cho nhà phát hành.'),
            ),
          ],
      };
}
