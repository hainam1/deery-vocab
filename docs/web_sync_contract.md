# Hợp đồng đồng bộ Web ↔ App

> Cập nhật 24/12/2026. Dành cho người làm bản web dùng chung tài khoản, xu, thú cưng và trận đấu với app.
> Đã kiểm chứng trên Supabase cục bộ. Production và Staging **chưa** có các migration `202612*`.

## 1. Chọn cách làm web

| Cách | Khi nào dùng | Việc phải làm |
|---|---|---|
| **Dùng chính bản Flutter Web của repo này** (khuyên dùng) | Muốn web giống app và không viết lại logic | `flutter build web --release` với `SUPABASE_URL`, `SUPABASE_ANON_KEY`; bố cục rộng đã có sẵn |
| Viết web riêng (React, Next…) | Cần SEO hoặc giao diện khác hẳn app | Gọi đúng các RPC ở mục 3–5; không tự tính xu, điểm hay kết quả |

Dù chọn cách nào, máy chủ là nơi duy nhất quyết định số xu, giá, đáp án và người thắng.

## 2. Quy tắc chung

- Đăng nhập bằng Supabase Auth. Mọi RPC lấy người dùng từ phiên đăng nhập; không gửi `user_id`.
- Client không ghi thẳng `users.total_coins`, `coin_ledger`, kho đồ hay trận đấu; database từ chối.
- `p_operation_id` là UUID tạo **trước** lần gửi đầu. Khi mất mạng, gửi lại **cùng** UUID để không bị trừ xu hai lần.
- Lỗi nghiệp vụ trả về mã trong `message` (ví dụ `insufficient_coins`). Web tự dịch mã thành câu.
- `PGRST202` hoặc `PGRST205` nghĩa là máy chủ chưa có migration tương ứng: hiện "chưa sẵn sàng", không báo lỗi mạng.

## 3. Xu và cửa hàng

Luật xu và bảng giá: [coin_rules_plan.md](coin_rules_plan.md).

| RPC | Tham số | Kết quả hoặc mã lỗi |
|---|---|---|
| `get_shop_state` | không | `{user_id, balance, loadout, deals_end_at, items[]}` |
| `purchase_shop_item` | `p_operation_id, p_item_id, p_expected_price, p_quantity` (1–10) | Lỗi: `insufficient_coins`, `price_changed`, `already_owned`, `item_unavailable`, `operation_conflict`, `invalid_purchase`, `profile_not_found` |
| `equip_shop_item` | `p_item_id, p_equipped` | Lỗi: `item_not_owned`, `slot_required`, `item_not_equippable` |

- `loadout`: `{pet, background, map, head?, face?, neck?, back?, hand?, companion?, effect?}`, giá trị là ID vật phẩm.
- `items[]`: `{id, name, description, price, list_price, is_reward, rarity, category, slot, effect, max_quantity, quantity}`.
- `category`: `pet`, `accessory`, `companion`, `background`, `map`, `effect` hoặc `skill`. Gặp giá trị lạ thì bỏ qua món đó.
- `map` là nền bản đồ học tập ở Trang chủ. Luôn có giá trị, mặc định `map_forest`. Đường dẫn mở thẳng mục này: `/pet-shop?tab=map`.
- `price` là giá đang bán, đã trừ ưu đãi; gửi đúng số này trong `p_expected_price`. Món đang giảm có `price` nhỏ hơn `list_price`. Ưu đãi đổi lúc `deals_end_at`; khi đó giá cũ trả lỗi `price_changed`.
- Món có `is_reward` không bán, chỉ nhận từ nhiệm vụ.
- Người dùng có thể đổi đồ trên thiết bị khác. Gọi lại `get_shop_state` khi tab được mở trở lại, và khi `users.total_coins` nhận qua Realtime khác `balance` đang giữ. Việc chỉ đổi đồ, không tốn xu, không phát sự kiện Realtime.
- Lịch sử xu: đọc bảng `coin_ledger` (chỉ thấy dòng của mình).
- Hình thú cưng, phụ kiện, bối cảnh và bản đồ học tập được vẽ bằng code trong [art/](../lib/features/pet_shop/presentation/art/), không có file ảnh. Web viết riêng phải vẽ lại hoặc xuất SVG.

### Nhiệm vụ

| RPC | Tham số | Kết quả hoặc mã lỗi |
|---|---|---|
| `get_quest_board` | không | `{user_id, day_ends_at, week_ends_at, quests[]}` |
| `claim_quest` | `p_quest_id, p_period` | Trả lại cả bảng mới. Lỗi: `quest_not_ready`, `quest_locked`, `quest_expired` |

- `quests[]`: `{id, board, chapter, metric, title, detail, goal, progress, coins, period, unlocked, claimed, reward, items}`.
- `board`: `daily`, `weekly`, `journey`, `achievement` hoặc `collection`. Gặp giá trị lạ thì bỏ qua.
- Gửi lại nguyên giá trị `period` nhận được. Gọi lặp lại an toàn: mỗi kỳ chỉ trả một lần.
- `reward` là món quà kèm theo, `items` là các món của bộ sưu tập. Cả hai có cùng dạng với `items[]` của cửa hàng.
- Sau khi nhận, gọi lại `get_shop_state` để cập nhật số xu và kho đồ. Sau khi mua đồ, gọi lại `get_quest_board`.

## 4. Đấu trường

| RPC | Tham số |
|---|---|
| `create_arena_match` | `p_operation_id, p_guest_id` (null = đấu tập), `p_bet` (đã bỏ: từ migration `20261230100000` máy chủ bỏ qua, luôn là 0; client mới không gửi), `p_game` (mặc định `quiz`), `p_language` (`vi`, `en`, `zh`, `ja`, `ko`, `fr`, `de`, `es`, `it`, `pt`, `ru`) và `p_level` (`easy`, `medium`, `hard`, `extreme`, `mix`); bỏ trống hai tham số cuối thì lấy theo hồ sơ người chơi. `chain`, `scramble`, `missing` không có cho `zh`, `ja`, `ko`, `vi`: lỗi `game_not_in_language` |
| `respond_arena_match` | `p_match_id, p_accept` |
| `leave_arena_match` | `p_match_id`: hủy hoặc từ chối lời mời, hoặc rời trận; trận đóng ngay |
| `get_arena_live` | `p_match_id`, chỉ cho trận với bạn bè → `{match, phase, position, starts_in_ms, expires_in_ms, turn, opponent}` |
| `get_arena_invites` | không → `[{match, expires_in_ms}]` |
| `send_arena_emote` | `p_match_id, p_emote` (`laugh`, `love`, `wow`, `cry`, `angry`, `clap`, `fire`, `good`), trong 10 phút sau trận |
| `list_arena_matches` | không |
| `get_arena_match` | `p_match_id` (kèm phần xem lại khi trận đã xong) |
| `next_arena_question` | `p_match_id` → câu hỏi, hoặc `null` khi hết; chỉ cho đấu tập, trận với bạn bè báo lỗi `update_required` |
| `use_arena_skill` | `p_match_id, p_position, p_skill` (`fifty`, `time`, `shield`, `double`) |
| `answer_arena_question` | `p_match_id, p_position`, rồi `p_choice` hoặc `p_text` (cả hai null = hết giờ) |

- `get_friends_presence` (không tham số) → `{"<id bạn>": "online" | "idle"}`, chỉ gồm bạn bè hai bên đã chấp nhận, đang mở app hoặc vừa rời app chưa quá năm phút (vẫn là `online`; cần migration `20261228120000`, đã lên Production ngày 26/12/2026); ai không có trong kết quả là offline. Trang Bạn bè gọi lại mỗi 30 giây khi đang hiện. Cần migration `20261228110000` (đã lên Production ngày 26/12/2026).
- Các hàm dưới đây cần migration `20261229100000` (đã lên Production ngày 27/12/2026):
  - `list_friends_by_activity` (không tham số) → danh sách ID bạn bè, ai dùng app gần nhất đứng trước, không kèm giờ.
  - Lớp, chỉ giáo viên của lớp: `add_learning_group_members` (`p_group_id, p_user_ids`) → số người vừa vào lớp; `delete_learning_group` (`p_group_id`); `list_learning_group_activity` (`p_group_id`) → `student_user_id, presence, days_ago` (null = chưa từng thấy); `get_learning_group_task_progress` (`p_task_id`) → `student_user_id, display_name, learned_word_count, is_done` (`learned_word_count` null = học viên không chia sẻ kết quả); `remind_learning_group_task` (`p_task_id`) → số người được nhắc, lỗi `reminded_recently`, `task_over`.
  - Nhóm chat, chỉ trưởng nhóm: `add_social_chat_group_members` (`p_conversation_id, p_member_ids`), `remove_social_chat_group_member` (`p_conversation_id, p_member_id`), `delete_social_chat_group` (`p_conversation_id`), `open_class_of_chat_group` (`p_conversation_id, p_create`) → ID lớp hoặc null.
- Ghim trong chat cần migration `20261229120000` (đã lên Production ngày 27/12/2026):
  - `list_chat_pins` (`p_conversation_id`) → `{can_pin, pins}`, tối đa 50 tin mới ghim nhất, kèm nội dung tin. Gọi lại mỗi 30 giây khi đang mở chat.
  - `set_chat_message_pin` (`p_conversation_id, p_message_id, p_pinned`). Lớp: chỉ giáo viên; nhóm bạn: mọi thành viên; chat riêng: cả hai người. Sai quyền: lỗi `pin_denied`.
  - Thông báo mới của lớp được ghim sẵn. Bài tập còn hạn luôn nằm trên thanh ghim, không cần gọi hàm nào.
- Đấu trường không còn cược và không thưởng khi thắng, hòa, thua (migration `20261230100000`, đã lên Production ngày 27/12/2026). `bet` vẫn có trong JSON trận (luôn 0 với trận mới) cho app cũ.
- Phần đấu cùng lúc cần migration `20261228100000` (đã lên Production ngày 26/12/2026).
- `phase`: `waiting`, `lobby`, `countdown`, `question`, `answered`, `reveal`, `over`. `turn` chỉ có ở `question`; `starts_in_ms` ở `countdown` và `reveal`; `expires_in_ms` ở `waiting`. `opponent`: `{score, answered, last_correct, here}`.
- Gọi `get_arena_live` mỗi 2 giây khi đang trong trận, thêm khi có tín hiệu Realtime và khi hết `starts_in_ms`. Lần gọi này cũng báo người chơi còn ở đó: im 30 giây là rời trận.
- `answer_arena_question` trả `{retry:true, turn}` khi khiên đỡ, còn lại `{retry:false, is_correct, choice, correct_index, answer, timed_out, points, score, finished}`.
- `game`: `quiz`, `chain`, `pairs`, `scramble`, `missing`, `listen`. `pairs` và `scramble` trả lời bằng `p_text`: chuỗi 4 chữ số (vị trí nghĩa của từng từ) hoặc từ tiếng Anh. Các trò khác dùng `p_choice` 0–3.
- Trận: `id, mode, game, status, end_reason, is_host, bet, question_count, created_at, expires_at, finished_at, answered, my_score, my_finished, opponent_finished, opponent_score, outcome, opponent`.
  - `status`: `waiting`, `in_progress`, `completed`, `cancelled`.
  - `end_reason`: `finished`, `forfeit`, `declined`, `withdrawn`, `expired`, `replaced`, `left`, `no_show`, `closed`.
  - Trận với bạn bè đã xong có thêm `can_emote, my_emote, my_emotes, opponent_emote, opponent_emotes`.
- Câu hỏi: `game, position, total, direction (en_vi|vi_en), prompt` (`pairs`: 4 từ nối bằng `|`)`, note, options` (`scramble`: các chữ cái)`, hint, removed, shield_ready, doubled, remaining_ms, score, used_skills, skills`.
- Đồng hồ chạy theo `remaining_ms` của máy chủ. Tải lại trang không được thêm giờ.
- Mã lỗi: `friend_required`, `match_already_open` (chi tiết `your_turn` hoặc `invite_received`, gợi ý là id trận), `friend_busy`, `too_many_challenges`, `update_required`, `invalid_emote`, `emote_closed`, `invalid_match`, `match_not_found`, `match_already_started`, `stake_age_restricted`, `stake_requires_lesson`, `stake_daily_limit`, `skill_limit`, `skill_already_used`, `skill_not_owned`, `turn_closed`, `invalid_choice`, `insufficient_coins`, `operation_conflict`, `profile_not_found`.

## 5. Thông báo và cập nhật tức thì

- Bảng `notifications`: người dùng đọc, xóa và đổi `is_read` của mình; không tự tạo được.
- `route` cho biết nơi mở khi bấm: `/friends`, `/pet-shop`, `/solo-arena` hoặc `/solo-arena/<id>`.
- Nghe Realtime trên `users` (số dư, chuỗi học), `notifications` và `solo_arena_matches`. Khi có tín hiệu thì gọi lại RPC; đừng cộng trừ xu ở client.

## 6. Ngôn ngữ

- Giao diện chỉ có tiếng Việt và tiếng Anh. Khóa dịch là chính câu tiếng Việt; bản tiếng Anh ở [en.dart](../lib/core/i18n/catalogs/en.dart). Web viết riêng nên xuất file này sang JSON.
- Lựa chọn giao diện lưu **trên từng thiết bị** (`app_interface_language`), không theo tài khoản.
- Ngôn ngữ muốn học lưu theo tài khoản (`user_language_profiles.learning_language_code`), có 13 lựa chọn. Quét ảnh trả từ bằng ngôn ngữ này, nghĩa theo tiếng Việt hoặc tiếng Anh. Danh sách phải giống nhau ở app, migration `20261224150000` và `gemini-vision-scan`.
- Đấu trường vẫn dùng bộ từ tiếng Anh.

### Ảnh và album

- Đồng bộ chỉ chạy sau khi người dùng đồng ý; `user_settings.photo_sync_enabled` áp dụng cho cả tài khoản.
- Ảnh nằm trong kho riêng tư `photo_notes`, đường dẫn `{user}/{media}/display.webp` hoặc `.jpg`. Kích thước và SHA-256 phải khớp `media_assets`.
- Client nén ảnh cạnh dài tối đa 1024 px, WebP 82, hoặc JPEG 85 khi trình duyệt không ghi được WebP. Gửi quét và lưu cùng một file.
- Thiết bị khác nhận tín hiệu qua `library_change_events` rồi kéo phần thay đổi. Ảnh tải khi hiển thị.
- Album và ảnh trong album: dòng có `updated_at` mới hơn thắng; xóa là đánh dấu, không xóa dòng.

## 7. Phần web chưa ngang app

| Phần | Hiện trạng trên web |
|---|---|
| Lịch ôn từ (SRS) | Chưa có hợp đồng đồng bộ, kể cả giữa hai điện thoại |
| Trạng thái đã đọc của chat | Từ `20261225110000` lưu trên máy chủ (`chat_read_positions`), dùng chung cho web và app. Chỉ chính chủ đọc được, không phải dấu "đã xem" |
| Bạn bè, nhóm, chat | Client mở với Staging, máy chủ cục bộ, và Production khi build với `SOCIAL_PRODUCTION=true`; chỉ dùng cờ này sau khi chạy đủ migration trên Production |
| Email liên hệ cho bạn bè xem | Cần migration `20260924120000`; khi thiếu, Cài đặt chỉ hiện email |
| Font Trung, Nhật, Hàn | Flutter Web tải Noto từ mạng ở lần đầu |
| Thanh toán tiền thật | Chưa có |

## 8. Trước khi mở web cho người dùng

1. Sao lưu và chạy migration theo [PROD_ROLLOUT_CORE.md](release/PROD_ROLLOUT_CORE.md).
2. Thêm địa chỉ web vào danh sách redirect của Supabase Auth, và bật Google/Facebook theo [SOCIAL_SIGN_IN.md](release/SOCIAL_SIGN_IN.md).
3. Thử một tài khoản trên app và web cùng lúc: mua đồ ở app thì web phải đổi số dư, và ngược lại.
