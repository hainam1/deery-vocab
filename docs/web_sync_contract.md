# Hợp đồng đồng bộ Web ↔ App

> Cập nhật 23/12/2026. Dành cho người làm bản web dùng chung tài khoản, xu, thú cưng và trận đấu với app.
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
| `get_shop_state` | không | `{user_id, balance, loadout, items[]}` |
| `purchase_shop_item` | `p_operation_id, p_item_id, p_expected_price, p_quantity` (1–10) | Lỗi: `insufficient_coins`, `price_changed`, `already_owned`, `item_unavailable`, `operation_conflict`, `invalid_purchase`, `profile_not_found` |
| `equip_shop_item` | `p_item_id, p_equipped` | Lỗi: `item_not_owned`, `slot_required`, `item_not_equippable` |

- `loadout`: `{pet, background, head?, face?, neck?}`, giá trị là ID vật phẩm.
- `items[]`: `{id, name, description, price, rarity, category, slot, effect, max_quantity, quantity}`.
- Lịch sử xu: đọc bảng `coin_ledger` (chỉ thấy dòng của mình).
- Hình thú cưng, phụ kiện và bối cảnh được vẽ bằng code trong [art/](../lib/features/pet_shop/presentation/art/), không có file ảnh. Web viết riêng phải vẽ lại hoặc xuất SVG.

## 4. Đấu trường

| RPC | Tham số |
|---|---|
| `create_arena_match` | `p_operation_id, p_guest_id` (null = đấu tập), `p_bet` (0–200, bước 10) |
| `respond_arena_match` | `p_match_id, p_accept` |
| `cancel_arena_match` | `p_match_id` |
| `list_arena_matches` | không |
| `get_arena_match` | `p_match_id` (kèm phần xem lại khi trận đã xong) |
| `next_arena_question` | `p_match_id` → câu hỏi, hoặc `null` khi hết |
| `use_arena_skill` | `p_match_id, p_position, p_skill` (`fifty`, `time`, `shield`, `double`) |
| `answer_arena_question` | `p_match_id, p_position, p_choice` (null = hết giờ) |

- `answer_arena_question` trả `{retry:true, turn}` khi khiên đỡ, còn lại `{retry:false, is_correct, choice, correct_index, points, score, finished}`.
- Trận: `id, mode, status, end_reason, is_host, bet, question_count, created_at, expires_at, finished_at, answered, my_score, my_finished, opponent_finished, opponent_score, outcome, opponent`.
  - `status`: `waiting`, `in_progress`, `completed`, `cancelled`.
  - `end_reason`: `finished`, `forfeit`, `declined`, `withdrawn`, `expired`, `replaced`.
- Câu hỏi: `position, total, direction (en_vi|vi_en), prompt, options[4], removed, shield_ready, doubled, remaining_ms, score, used_skills, skills`.
- Đồng hồ chạy theo `remaining_ms` của máy chủ. Tải lại trang không được thêm giờ.
- Mã lỗi: `friend_required`, `match_already_open`, `too_many_challenges`, `invalid_match`, `match_not_found`, `match_already_started`, `stake_age_restricted`, `stake_requires_lesson`, `stake_daily_limit`, `skill_limit`, `skill_already_used`, `skill_not_owned`, `turn_closed`, `invalid_choice`, `insufficient_coins`, `operation_conflict`, `profile_not_found`.

## 5. Thông báo và cập nhật tức thì

- Bảng `notifications`: người dùng đọc, xóa và đổi `is_read` của mình; không tự tạo được.
- `route` cho biết nơi mở khi bấm: `/friends`, `/pet-shop`, `/solo-arena` hoặc `/solo-arena/<id>`.
- Nghe Realtime trên `users` (số dư, chuỗi học), `notifications` và `solo_arena_matches`. Khi có tín hiệu thì gọi lại RPC; đừng cộng trừ xu ở client.

## 6. Ngôn ngữ giao diện

- 7 ngôn ngữ: `vi`, `en`, `zh`, `ja`, `ko`, `es`, `fr`. Mặc định theo ngôn ngữ máy; ngôn ngữ ngoài danh sách dùng tiếng Anh.
- Lựa chọn lưu **trên từng thiết bị** (`app_interface_language`), không lưu theo tài khoản. App và web vì vậy có thể khác nhau.
- Khóa dịch là chính câu tiếng Việt; từ điển ở [catalogs/](../lib/core/i18n/catalogs/). Web riêng nên xuất các file này sang JSON thay vì dịch lại.
- Tên vật phẩm, thông báo và mô tả xu từ máy chủ là tiếng Việt. Client dịch bằng cùng từ điển, xem [tr.dart](../lib/core/i18n/tr.dart).
- Bản dịch do máy tạo, chưa có người bản ngữ duyệt. Một số tên emoji, sticker và quốc gia mới có tiếng Anh.

## 7. Phần web chưa ngang app

| Phần | Hiện trạng trên web |
|---|---|
| Ảnh quét và Thư viện | Lưu trong trình duyệt; sao lưu đám mây đang tắt trên web |
| Album và lịch ôn từ (SRS) | Chưa có hợp đồng đồng bộ, kể cả giữa hai điện thoại |
| Bạn bè, nhóm, chat | Client chỉ mở khi chạy với Staging; nơi khác hiện "chưa sẵn sàng" |
| Email liên hệ cho bạn bè xem | Cần migration `20260924120000`; khi thiếu, Cài đặt chỉ hiện email |
| Font Trung, Nhật, Hàn | Flutter Web tải Noto từ mạng ở lần đầu |
| Thanh toán tiền thật | Chưa có |

## 8. Trước khi mở web cho người dùng

1. Sao lưu và chạy migration theo [PROD_ROLLOUT_CORE.md](release/PROD_ROLLOUT_CORE.md).
2. Thêm địa chỉ web vào danh sách redirect của Supabase Auth, và vào Google/Facebook nếu dùng.
3. Thử một tài khoản trên app và web cùng lúc: mua đồ ở app thì web phải đổi số dư, và ngược lại.
