# Kế hoạch rule xu (Capy Coins)

## Luật đã chốt và triển khai ngày 2026-12-23

Chủ dự án giao quyền thiết kế; phần này trả lời các câu hỏi ở mục 9 và thay cho mọi nhận định "chưa triển khai" bên dưới. Đã kiểm chứng trên Postgres cục bộ, chưa lên Staging hay Production.

**Nhận xu**

| Nguồn | Xu |
|---|---:|
| Tài khoản mới | 100 (một lần) |
| Hoàn thành bài: đủ mục tiêu / từ 150% / từ 200% | 100 / 130 / 150 |
| Hoàn thành muộn, cùng ba mức | 67 / 87 / 100 |
| Chơi lại bài | 1/3 mức thưởng |
| Chuỗi bài học 3 / 7 / 14 / 30 / 60 / 100 ngày | 30 / 70 / 150 / 300 / 600 / 1000 |
| Thắp lửa thủ công | 0 |
| Nhiệm vụ | Xem bảng nhiệm vụ bên dưới |

**Giá cửa hàng**

| Nhóm | Vật phẩm |
|---|---|
| Thú cưng | Capy (tặng), Miu 500, Deery 600, Shibo 800, Pingo 1200, Ryu 2500 |
| Đội đầu | Nón lá 120, Mũ tiệc 150, Vòng hoa 220, Mũ cử nhân 400, Vương miện 900 |
| Mặt và cổ | Kính tròn 150, Kính râm 250, Nơ 140, Khăn 180, Huy chương 500 |
| Bối cảnh | Đồng cỏ (tặng), Bãi biển 300, Hoa anh đào 450, Suối nóng 700, Ngân hà 1000 |
| Kỹ năng (dùng một lần, giữ tối đa 99) | Thêm 10 giây 30, Loại 50% 40, Khiên 60, Nhân đôi 80 |

Bản mở rộng thêm 59 món, tổng cộng 84. Giá từng món nằm trong [migration nhiệm vụ và cửa hàng](../supabase/migrations/20261224100000_add_quests_and_shop_expansion.sql).

| Nhóm thêm mới | Số món | Khoảng giá |
|---|---:|---|
| Thú cưng | 10 | 450–2800 |
| Phụ kiện, có thêm vị trí sau lưng và cầm tay | 23 | 90–950 |
| Bạn nhỏ đi cùng thú cưng | 6 | 250–900 |
| Hiệu ứng | 6 | 180–700 |
| Bối cảnh | 8 | 400–1200 |
| Quà hành trình, không bán | 6 | 0 |

**Nền bản đồ học tập** thêm 12 món, thành 96. Nguồn: [migration nền bản đồ](../supabase/migrations/20261224110000_add_learning_map_themes.sql).

| Bản đồ | Cách có |
|---|---|
| Rừng xanh | Tặng sẵn |
| Sa mạc cổ đại 350, Quần đảo kho báu 500, Thung lũng tuyết 550, Quê hương Việt Nam 650, Vương quốc kẹo 700, Xứ sở khủng long 850, Lòng biển sâu 900, Đêm hội hoa đăng 1100, Du hành vũ trụ 1500 | Mua bằng xu |
| Công viên kỳ diệu | Thành tựu: thắng 15 trận đấu trường |
| Vương quốc trên mây | Thành tựu: 30 ngày có bài học |

**Kệ xu hướng** thêm 146 món, tổng cộng 242. Nguồn: [migration kệ xu hướng](../supabase/migrations/20261224170000_add_trend_shop_items.sql).

| Nhóm | Món mới | Tổng | Giá món mới (xu) |
|---|---|---|---|
| Thú cưng: 12 con giáp, 12 nhân vật xu hướng | 24 | 41 | 450–2600 |
| Phụ kiện: 12 đội đầu, 5 trên mặt, 5 quanh cổ, 5 sau lưng, 9 cầm tay | 36 | 72 | 110–980 |
| Bạn nhỏ | 22 | 29 | 250–950 |
| Hiệu ứng | 22 | 28 | 200–720 |
| Bối cảnh | 21 | 35 | 380–1200 |
| Bản đồ | 21 | 33 | 380–1500 |

- Tất cả mua bằng xu, chỉ để trang trí, không có món nào cho lợi thế khi đấu.
- Kỹ năng giữ nguyên 4 món. Mỗi kỹ năng là một luật thật do máy chủ tính trong trận, nên thêm kỹ năng phải thiết kế và cân bằng riêng.
- Mọi hình đều tự vẽ bằng code, không dùng nhân vật có bản quyền.

- Mỗi ngày có 4 món giảm 25%, làm tròn xuống bội số của 10. Ưu đãi giống nhau cho mọi người và đổi lúc 0 giờ Việt Nam. Kỹ năng và quà hành trình không giảm giá.

- Vật phẩm đã mua không hoàn xu. Chưa có nạp xu bằng tiền thật.
- Mua đồ không làm tụt hạng theo ngày, tuần, tháng.

**Nhiệm vụ**

| Bảng | Nội dung | Thưởng |
|---|---|---|
| Hằng ngày | 3 nhiệm vụ đổi theo người và theo ngày: học, đấu, khám phá | 15–20 xu mỗi nhiệm vụ |
| Rương hằng ngày | Nhận đủ 3 nhiệm vụ | 10 xu + 1 Thêm 10 giây |
| Hằng tuần | 3 nhiệm vụ cố định + 1 thử thách đổi theo tuần | 25–40 xu mỗi nhiệm vụ |
| Rương tuần | Nhận đủ 4 nhiệm vụ | 40 xu + 1 Khiên |
| Hành trình | 9 chương mở lần lượt, mỗi chặng ghi độ khó 1–4 | 20–150 xu mỗi chặng; cuối chương có quà riêng; thử thách phụ tặng avatar |
| Thành tựu | 12 mốc dài hạn | 30–300 xu; hai mốc tặng nền bản đồ thay cho xu |
| Bộ sưu tập | 34 bộ đồ | 90–540 xu, khoảng 10% giá cả bộ |

- Avatar đặc biệt có 12 cái, chỉ nhận trong Hành trình, không bán. Độ hiếm đi theo độ khó: Phổ thông ở chặng dễ và vừa, Hiếm ở chặng khó, Sử thi và Huyền thoại ở chặng rất khó.
- Quà cuối chương chỉ cần đủ số chặng chính, không bắt buộc làm thử thách phụ. Chương đã xong vẫn làm tiếp thử thách phụ được.

**Chống lạm phát** (migration `20261224240000`)

| Xu thưởng thêm đã nhận trong tuần | Nhiệm vụ ngày và tuần trả |
|---|---|
| Dưới 250 | 100% |
| Từ 250 | 50% |
| Từ 400 | 25% |

- Xu thưởng thêm gồm nhiệm vụ ngày và tuần, săn từ, vàng thú cưng chung, giải lớp. Chỉ nhiệm vụ ngày và tuần bị giảm; vật phẩm trong rương, xu bài học và Hành trình luôn trả đủ.
- App báo rõ khi mức xu đang giảm, và số xu ghi trên nhiệm vụ là số sẽ nhận.
- Hai người chỉ cược được 3 trận có kết quả trong 7 ngày, để không dùng tài khoản phụ chuyển xu.
- Ước tính bằng mô hình với thói quen giả định, chưa phải số liệu người dùng: người học rất nhiều nhận khoảng 1.862 xu mỗi tuần thay vì 2.096; người học ít và vừa không đổi.

- Máy chủ đo tiến độ từ bài học, trận đấu và ảnh quét đã ghi nhận. Client không gửi tiến độ.
- Mỗi nhiệm vụ trả một lần trong mỗi kỳ. Phải bấm nhận trong kỳ đó; sang ngày hoặc tuần mới thì phần chưa nhận mất.
- Ngày và tuần tính theo múi giờ trong hồ sơ, tuần bắt đầu từ thứ Hai.
- Rương luôn ghi rõ bên trong có gì; không có vật phẩm ngẫu nhiên.
- Thắp lửa thủ công không tính cho nhiệm vụ. Chưa có nhiệm vụ cần bạn bè vì Bạn bè còn khóa ngoài Staging.

**Đấu trường**

- Sáu trò: Đố nghĩa, Đúng hay Sai, Ghép cặp, Xếp chữ, Chữ còn thiếu, Nghe chọn từ. Luật xu giống nhau ở mọi trò. Nối từ đã bỏ từ 2026-12-25: không mở trận mới được trong app, trận cũ vẫn chơi nốt và xem lại được. Máy chủ vẫn nhận Nối từ cho bản web cũ.
- Đúng hay Sai: một từ kèm một nghĩa, 8 giây mỗi câu, có ở cả 11 ngôn ngữ. Đúng được 100 điểm và điểm tốc độ như các trò khác, sai bị trừ 100, bỏ qua 0 điểm; tổng điểm không xuống dưới 0. Không có 50:50. Khiên chặn điểm trừ, không cho chọn lại.
- Mức trừ chọn theo mô phỏng 40.000 trận: người đoán bừa thắng người biết nửa số từ và bỏ qua phần còn lại 31% số trận nếu trừ 50, và 18% nếu trừ 100.
- 10 câu, mỗi câu 15 giây; Ghép cặp và Xếp chữ 25 giây. Đúng được 100 điểm và tối đa 50 điểm tốc độ, tính trong 15 giây đầu. Mỗi trận dùng tối đa 2 kỹ năng. Với Ghép cặp và Xếp chữ, 50:50 mở sẵn nửa đầu đáp án.
- Đấu tập với Capy máy không cược. Đấu bạn bè cược 0–200 xu, bước 10; người thắng nhận cả hai phần, không thu phí.
- Hòa, từ chối, rút lời mời hoặc hết hạn khi chưa ai chơi: hoàn cược. Trận hết hạn sau 24 giờ; nếu chỉ một người đã chơi xong thì người đó thắng.
- Rời trận: đã vào chơi mà quá 5 phút sau khi câu đang mở hết giờ vẫn không quay lại thì tính là chơi xong với số điểm đang có, câu chưa trả lời được 0 điểm. Cả hai cùng xong hoặc cùng rời thì trận kết thúc theo điểm. Người đã nhận lời mà chưa vào chơi vẫn có đủ 24 giờ. Rời trận không tính vào nhiệm vụ chơi trận.
- Mời lại: trận chỉ còn chờ người kia không chặn lời mời mới. Chỉ bị chặn khi mình chưa chơi xong trận trước, hoặc hai người đang có một lời mời chưa trả lời.
- Trận cược còn đang chơi cũng tính vào giới hạn 3 trận mỗi 7 ngày của hai người.
- Muốn cược phải từ 13 tuổi, đã nhận thưởng ít nhất một bài học và không quá 5 trận cược trong 24 giờ.
- Điểm đối thủ được giấu tới khi mình chơi xong.

## Đồng bộ GitHub ngày 2026-10-07

Đã nhập source Home từ `origin/home` tại `664a7c9` theo yêu cầu đồng bộ toàn bộ chức năng mới. Hai game ảnh, session SQLite, đồng bộ kết quả, thưởng xu vàng và leaderboard đã có implementation; nhận định scaffold/chưa triển khai bên dưới là snapshot trước đồng bộ. Luồng Home hiện hành được mô tả trong [home.md](../home.md); kiểm chứng bản tích hợp và khác biệt với các đề xuất cũ nằm trong [github-home-sync-2026-10-07.md](github-home-sync-2026-10-07.md). Các rule đề xuất chưa khớp implementation không được xem là đã nghiệm thu hoặc tự động thay thế contract hiện hành.


Trạng thái: **đề xuất để duyệt, chưa triển khai giao dịch**. Phạm vi: xu gắn với tài khoản, cấp xu, tiêu xu, hoàn/điều chỉnh, hiển thị số dư; Pet Shop, Solo Arena và nạp xu chỉ áp dụng khi từng tính năng được mở. `study_points` là điểm học tập và **không** được cộng vào số dư xu. Scan credit là hạn mức AI Scan, **không** phải xu.

## 1. Bằng chứng hiện trạng và ranh giới

- `public.users.total_coins` là `int default 100 check (total_coins >= 0)` trong migration `20260725204011_initial_schema.sql`; trigger `handle_new_user` chỉ điền ID/email/tên, nên default 100 được dùng cho tài khoản mới. Đây là **hiện trạng schema**, chưa phải quyết định sản phẩm về thưởng đăng ký.
- Migration `20260730151830_harden_onboarding_security.sql` chỉ cấp quyền `UPDATE` một số cột hồ sơ, không có `total_coins` hoặc `study_points`. Client hiện không có quyền cập nhật trực tiếp hai cột này qua role `authenticated` theo migration đó. Cần kiểm chứng grant thực tế ở môi trường đích trước rollout.
- `UserSupabaseDataSource.addXpAndCoins` vẫn đọc hồ sơ rồi ghi lại cả điểm và xu. `ShopSupabaseDataSource.purchaseItem` đọc số dư, trừ xu, ghi inventory, ghi purchase bằng các request riêng; `itemPrice` và `userId` do caller truyền. Không có transaction xuyên bốn bước, khóa số dư hay idempotency được thể hiện trong code này.
- Pet Shop là coming-soon UI; Solo Arena là scaffold, `createMatch` chỉ tạo hàng trận với `bet_amount`; PaymentService trả kết quả giả lập. `PROJECT_STATUS.md` và `plan_business.md` chưa xem các luồng này là đã tích hợp. Không gọi các datasource/scaffold này là đường giao dịch xu đã hoạt động.
- Tài liệu này không sửa schema, migration, client, cloud hay `db_status.md`. Khi triển khai bất kỳ thay đổi DB/Supabase nào, cập nhật `db_status.md` cùng increment theo `AGENTS.md`.

## 2. Ngôn ngữ và mô hình chuẩn đề xuất

| Khái niệm | Định nghĩa/rule |
|---|---|
| `owner` | `auth.uid()` sau khi server xác thực. Client không được chỉ định chủ sở hữu có hiệu lực bằng `userId` trong body. |
| `balance` | Số xu **đã xác nhận** của một tài khoản, kiểu số nguyên. Không dùng `double`, không chấp nhận âm, `null` hoặc overflow. |
| `event` | Một nguyên nhân nghiệp vụ có ID ổn định làm thay đổi xu: cấp thưởng, mua vật phẩm, hoàn xu, điều chỉnh, đặt cược/trả cược. |
| `operation_id` | ID duy nhất do client/server tạo trước lần gửi đầu, giữ nguyên qua retry của cùng thao tác. Cùng ID nhưng payload khác phải báo xung đột. |
| `source_key` | Khóa duy nhất của nguồn thưởng/hoàn/nạp đã được server xác minh; ví dụ `(source_type, source_id, owner)`. Cản phát xu hai lần qua hai `operation_id` khác nhau. |
| `ledger` | Nhật ký append-only của các biến động xu đã commit, có owner, amount có dấu, loại, nguồn, operation ID, thời gian server và số dư sau giao dịch. Sửa sai bằng event bù, không sửa/xóa event cũ. |
| Trạng thái UI | `confirmed` đọc từ server, `pending` chỉ mô tả thao tác chưa xác nhận, `unknown` khi chưa thể xác định kết quả. Số pending không được cộng vào số dư khả dụng. |

**Source of truth mục tiêu:** Postgres transaction phía server là nơi duy nhất chốt số dư và ledger. `public.users.total_coins` nên là số dư materialized được cập nhật trong cùng transaction với ledger; ledger là nguồn kiểm toán/đối soát. Hai giá trị phải khớp theo công thức tại mục 3. Client cache, Realtime và thông báo UI chỉ là bản sao. Đường ghi là RPC/handler được khóa quyền và kiểm chứng theo từng nghiệp vụ; không mở RPC “cộng N xu” tự do cho client.

## 3. Invariant toàn hệ thống

Mức vi phạm: **P0** = sai lệch số dư, phát/tiêu trùng, truy cập trái phép hoặc mất tính nguyên tử; chặn rollout và xử lý ngay. **P1** = sai hiển thị/phân loại khi số dư server vẫn đúng; sửa trước khi mở rộng rollout. Đây là mức nghiêm trọng của **vi phạm rule**, không phải mức ưu tiên triển khai tính năng.

| ID | Invariant bắt buộc | Mức vi phạm | Nơi enforce chính | Chứng minh |
|---|---|---|---|---|
| COIN-I01 | Với mỗi owner, `balance = SUM(committed ledger.amount)`, trong đó đúng một event `opening` chứa số dư đầu kỳ; không có event committed mà balance chưa đổi hoặc ngược lại. | P0 | Một DB transaction; job đối soát read-only | T-01, T-10 |
| COIN-I02 | `0 <= balance <= INT_MAX`; mọi `amount` là số nguyên khác 0 và không overflow. Giá 0 chỉ hợp lệ khi catalog đánh dấu vật phẩm miễn phí. | P0 | Constraint + RPC validation | T-02 |
| COIN-I03 | Một `operation_id` có tối đa một kết quả committed; cùng ID/cùng payload trả lại kết quả cũ, cùng ID/khác payload bị từ chối. | P0 | Unique index + RPC | T-03 |
| COIN-I04 | Một `source_key` chỉ phát xu một lần cho đúng owner. | P0 | Unique index + kiểm tra nguồn server | T-04 |
| COIN-I05 | Client không thể sửa số dư, ledger, giá, tồn kho, kết quả trận, trạng thái thanh toán hoặc sự kiện thưởng để tự tạo xu. | P0 | GRANT/RLS + server authorization | T-05 |
| COIN-I06 | Tiêu xu chỉ commit nếu số dư khả dụng tại thời điểm khóa tài khoản đủ; không có âm số dư hoặc hai giao dịch đồng thời cùng tiêu một khoản. | P0 | Row lock/atomic conditional update trong DB | T-06 |
| COIN-I07 | Một purchase committed tương ứng đúng một debit và đúng một quyền sở hữu/vật phẩm; mọi thành phần cùng commit hoặc cùng rollback. | P0 | DB transaction | T-07 |
| COIN-I08 | Một lần đặt/trả cược, hoàn hoặc điều chỉnh chỉ gắn với đúng một sự kiện nguồn và đúng một chuyển trạng thái hợp lệ. | P0 | DB state machine + unique source key | T-08 |
| COIN-I09 | Số dư của tài khoản A không lộ sang B qua API, cache, Realtime, đăng xuất/đổi tài khoản. | P0 | RLS + cache owner fence | T-09 |
| COIN-I10 | Xu, điểm học tập và scan credit có ledger/nguồn riêng; không tự quy đổi hoặc chi chéo. | P1 | Domain contract + API validation | T-11 |

`opening_balance`: khi migration ledger diễn ra, tạo đúng một event `opening` cho **số dư thực tế được xác minh** của mỗi tài khoản hiện hữu. Tài khoản mới có đúng một event khởi tạo theo chính sách sản phẩm đã duyệt. Không cộng mặc định 100 lần nữa trên tài khoản cũ. Đối soát lệch phải cảnh báo và chặn phát hành/tiêu trên tài khoản liên quan cho tới khi sửa bằng quy trình có audit; không âm thầm sửa số dư.

## 4. Rule nghiệp vụ: điều kiện vào → kết quả ra

| ID | Điều được phép xảy ra; điều kiện đầu vào | Kết quả thành công | Tuyệt đối không được xảy ra; lỗi/edge case | Enforce | Test | Mức |
|---|---|---|---|---|---|---|
| COIN-01 Khởi tạo | Auth tạo tài khoản mới; chưa có `opening` cho owner. | Tạo profile và đúng một số dư khởi tạo theo chính sách, có `opening` cùng transaction. | Trigger chạy lại hoặc retry không cấp lần hai; không suy ra 100 xu khi không có profile. Lỗi tạo profile phải rollback hoặc đánh dấu account chưa sẵn sàng. | DB trigger/RPC | T-01, T-03 | P0 |
| COIN-02 Cấp thưởng học tập | Server xác minh activity đủ điều kiện, owner, rule version, source ID chưa dùng, quota/cooldown theo cấu hình đã duyệt. | Một credit với amount do rule server xác định; trả `balance_after` và event ID. | Client gửi `coinsGained`/`xpGained` không là bằng chứng; repeat, activity giả, activity bị hủy, amount âm/0 không cấp xu. Nếu học offline, chỉ cấp sau khi server xác minh; không xác minh được thì giữ pending hoặc từ chối. | Nguồn activity + reward RPC | T-04, T-12 | P0 |
| COIN-03 Mua bằng xu | Owner đã xác thực; item đang bán; giá lấy từ catalog server; chưa sở hữu nếu item chỉ mua một lần; số dư đủ tại lúc commit. | Trừ đúng giá, thêm inventory và purchase receipt với cùng operation ID; trả số dư và item. | Không tin `itemPrice`, `paymentMethod`, `userId` từ client; item hết bán/đổi giá/đã sở hữu/thiếu xu thì không có debit hay inventory. Cần chính sách riêng cho item mua lặp. | Purchase RPC trong DB | T-06, T-07 | P0 |
| COIN-04 Hoàn xu | Có purchase/charge gốc committed; lý do hợp lệ; actor có quyền; tổng số đã hoàn và số xin hoàn không vượt số đã trừ. | Credit bù gắn event gốc và receipt; cập nhật/thu hồi item theo chính sách đã duyệt trong cùng transaction. | Không replay cùng yêu cầu hoàn, không hoàn quá số đã trả, không xóa event gốc. Việc cho phép hoàn một phần và xử lý item đã dùng/equip phải được duyệt trước khi thực thi. | Refund RPC + audit | T-08 | P0 |
| COIN-05 Điều chỉnh thủ công | Actor quản trị được ủy quyền, có lý do/ticket, amount và owner hợp lệ, giới hạn quyền. | Event bù có actor và reason; balance thay đổi atomically. | Client thường không gọi được; không chỉnh trực tiếp cột balance hay sửa ledger; debit không vượt số dư trừ khi có chính sách nợ được duyệt. | Privileged server path | T-05, T-08 | P0 |
| COIN-06 Đặt cược Solo | Chỉ khi Solo Arena được mở và chính sách cược được duyệt; match hợp lệ, hai bên đủ xu, match chưa bắt đầu. | Giữ/trừ tiền cược đúng một lần mỗi bên và chuyển match sang trạng thái chơi cùng transaction. | Không cho một bên đặt cược nhiều lần, tự ghi thắng/thua, cược âm/0 hoặc vượt giới hạn. Không cho match bắt đầu khi một bên chưa lock cược. | Match RPC/state machine | T-08, T-13 | P0 |
| COIN-07 Kết toán Solo | Kết quả trận được server xác minh; match đang chơi; chưa kết toán. | Credit thưởng/trả cược theo công thức đã duyệt, chuyển match sang completed cùng transaction. | Không tin `winner_id`/score do một client tự gửi; không trả hai lần; hòa/ngắt mạng/timeout/cancel phải có công thức rõ trước rollout. | Settlement RPC | T-08, T-13 | P0 |
| COIN-08 Nạp xu bằng tiền | Chỉ khi payment được mở; receipt/webhook được xác minh phía server, đúng product/owner/currency, external transaction ID chưa dùng. | Credit đúng gói xu và lưu tham chiếu thanh toán đã xác thực. | `PaymentService.processPayment` giả lập hoặc client báo success không cấp xu; webhook lặp không cấp lần hai; chargeback dùng event đảo theo policy. | Payment verifier + credit RPC | T-04, T-14 | P0 |
| COIN-09 Hiển thị | Owner đọc balance của chính mình; payload hợp lệ và có phiên hiện hành. | UI hiển thị số dư confirmed, thời điểm cập nhật và trạng thái pending/unknown khi cần. | Không hiển thị cache tài khoản khác; không dùng số dư stale làm quyết định mua; Realtime đến lệch thứ tự không được giảm phiên bản đã xác nhận. | RLS + client repository | T-09, T-15 | P1 |

Các nguồn như daily quest, streak reward, quảng cáo thưởng, referral chưa có rule định lượng/nguồn xác minh trong repo. Mỗi nguồn mới phải có `source_key`, bằng chứng đủ điều kiện, mức thưởng, giới hạn, thời gian hiệu lực, cơ chế thu hồi và test giống COIN-02 trước khi bật. Không gộp rewarded-ad scan credit vào xu nếu chưa có quyết định sản phẩm riêng.

## 5. State, offline, retry và concurrency

### State của thao tác xu

`created_local` → `submitted` → một trong `committed`, `rejected`, `unknown`.

- `committed` và `rejected` là kết quả cuối theo `operation_id`; retry trả lại đúng kết quả đã lưu. `unknown` nghĩa là client mất ACK hoặc timeout, **không** có nghĩa thất bại. Client truy vấn trạng thái cùng ID rồi mới cho thử lại.
- Không tạo `operation_id` mới cho cùng tap/retry. Chặn double-tap ở UI chỉ giúp UX; unique key và transaction trên server mới là bảo đảm.
- Khi offline, đọc số dư confirmed gần nhất nếu cache thuộc đúng owner và ghi rõ là số dư cũ. Mua, nạp, hoàn, cược không được xác nhận offline. Có thể queue ý định thưởng học tập nếu có bằng chứng activity và ID ổn định; chỉ server mới cấp xu sau sync. Việc có queue thưởng hay không là quyết định sản phẩm/thiết kế nguồn activity.
- Mọi mutation tuần tự hóa theo owner ở DB; hai thiết bị và retry cùng lúc phải cho kết quả tương đương một thứ tự commit hợp lệ. Không dùng read-modify-write ở Flutter.
- Client đổi tài khoản, logout hoặc token hết hạn: hủy/ẩn pending của phiên cũ và xóa/partition cache theo owner. Request cũ khi tới server vẫn được xét theo auth tại thời điểm xử lý; kết quả không hiển thị trên phiên owner khác.

### Lỗi giữa chừng

| Điểm lỗi | Kết quả bắt buộc |
|---|---|
| Trước khi bắt đầu DB transaction | Không có ledger, balance, inventory hay purchase mới. Client có thể retry cùng ID. |
| Sau validation nhưng trước commit | Toàn bộ transaction rollback; không cấp/trừ xu một phần. |
| DB commit thành công nhưng mất ACK | Query bằng operation ID trả receipt đã commit; không thực hiện thêm một biến động. |
| Inventory/receipt/settlement ghi lỗi | Rollback cả balance và ledger. |
| Realtime trễ, lặp hoặc đảo thứ tự | Re-fetch snapshot hoặc áp dụng version tăng dần; không suy ra balance bằng cách cộng event trên client. |
| Upstream payment/ads timeout | Không credit cho đến khi nguồn được xác minh; webhook/reconciliation retry theo external ID. |
| Job đối soát thấy lệch | Cảnh báo P0, tạm khóa mutation owner liên quan, điều tra; sửa bằng event bù có audit và quy trình được duyệt. |

## 6. Nơi enforce và hợp đồng API mục tiêu

1. **DB schema:** ledger append-only; unique `(owner, operation_id)` và unique `source_key` theo từng nguồn; `CHECK` amount/range; foreign key tới nguồn; trạng thái transaction; index tra cứu owner và source. Chỉ role server được ghi ledger/balance trực tiếp.
2. **DB transaction/RPC:** xác thực `auth.uid()` hoặc service actor; kiểm tra quyền theo loại event; đọc giá/rule từ server; khóa owner; ghi ledger, balance và tài nguyên liên quan trong một transaction; trả `{operation_id, status, event_id, balance_after, resource_id}`. `SECURITY DEFINER` chỉ khi thực sự cần, khóa `search_path`, thu hồi quyền `PUBLIC`, kiểm tra actor trong thân hàm, và cấp `EXECUTE` tối thiểu.
3. **Nguồn sự kiện:** activity học tập, catalog, match result, payment webhook có validator riêng. RPC generic cộng/trừ tùy ý không được mở cho authenticated client.
4. **Flutter:** tạo ID ổn định, gửi request, hiển thị `pending/unknown/confirmed`, reconcile sau reconnect; không tính toán số dư authoritative hoặc ghi thẳng `total_coins`. Thay đường `addXpAndCoins` và `purchaseItem` trước khi bật tính năng liên quan; tách XP và xu theo contract riêng.
5. **Quan sát:** metrics duplicate/conflict/insufficient/rollback, đối soát balance-ledger, log không chứa token, receipt thô hoặc dữ liệu nhạy cảm. Admin adjustment có audit actor/lý do.

## 7. Bộ test chấp nhận tối thiểu

| ID | Test và kỳ vọng |
|---|---|
| T-01 | Tạo tài khoản, replay trigger/init, migration opening cho tài khoản cũ: đúng một opening; balance bằng tổng ledger. |
| T-02 | Amount 0, âm sai chiều, `INT_MAX` overflow, balance âm, null và giá 0 sai catalog đều bị từ chối; không side effect. |
| T-03 | Gửi 10 request cùng ID song song: một event; retry cùng payload trả receipt cũ; khác payload nhận conflict. |
| T-04 | Hai ID khác nhau nhưng cùng activity/payment external ID: một credit. Nguồn giả/owner sai: 0 credit. |
| T-05 | REST/SQL với `anon`, user A, user B thử sửa `total_coins`, ledger, giá, inventory, kết quả trận và gọi RPC sai quyền: đều bị từ chối. |
| T-06 | Hai purchase song song khi chỉ đủ tiền cho một: đúng một thành công; balance không âm. |
| T-07 | Inject lỗi sau debit, sau inventory, sau receipt: rollback toàn bộ; retry cùng ID cho đúng một purchase. |
| T-08 | Refund/adjust/settle lặp, sai trạng thái, sai actor, vượt số tiền gốc: không phát/trừ lần hai. |
| T-09 | Hai tài khoản trên cùng thiết bị, logout/login, Realtime stale và cache cold restart: không lộ xu/cập nhật chéo. |
| T-10 | Tính lại tổng ledger cho nhiều owner; sai lệch tạo cảnh báo và khóa mutation theo chính sách. |
| T-11 | XP tăng không tự tăng xu; scan credit không đổi xu; xu không dùng thay scan credit. |
| T-12 | Activity hợp lệ/không hợp lệ, offline retry, quota, cooldown, ngày đổi múi giờ: chỉ cấp khi điều kiện server thỏa. |
| T-13 | Hai bên đặt cược, match cancel/draw/disconnect, kết toán cạnh tranh: bảo toàn tổng xu theo công thức đã duyệt. |
| T-14 | Payment mock/client success, webhook giả, webhook lặp, chargeback: chỉ receipt xác minh được cấp đúng một lần. |
| T-15 | UI timeout sau commit rồi reconnect: trạng thái unknown chuyển committed từ receipt cũ; không nhân đôi hiển thị hay gửi giao dịch mới. |

Test DB cần chạy trên Postgres local với ít nhất hai session thật cho concurrency, sau đó smoke có kiểm soát trên exact Staging. Không áp dụng migration, deploy hoặc ghi Production trong bước lập rule. Mỗi test phải kiểm tra cả balance, ledger và tài nguyên nghiệp vụ; chỉ HTTP success chưa đủ chứng minh invariant.

## 8. Thứ tự triển khai và cổng nghiệm thu

1. **Chốt quyết định sản phẩm** ở mục 9. Chưa chốt thì giữ UI giao dịch xu ở trạng thái coming soon và không gọi datasource cũ.
2. **Khóa đường ghi cũ và lập baseline:** kiểm tra grant/RLS trên môi trường đích; chặn hoặc thay mọi client path có thể ghi `total_coins`; snapshot/đối soát số dư hiện hữu, xác định account bất thường trước migration. Exit: T-05 pass, danh sách nguồn xu có owner.
3. **Ledger + opening + RPC lõi:** migration additive, backfill không cộng trùng, transaction/idempotency, quyền tối thiểu; cập nhật `db_status.md`. Exit: T-01 đến T-06 và T-10 pass local; dry-run/rollback rehearsal.
4. **Nguồn thưởng đầu tiên:** chỉ tích hợp activity có bằng chứng server, thay `addXpAndCoins`, test offline/retry. Exit: T-11, T-12, T-15 pass.
5. **Pet Shop:** server catalog + purchase atomic, thay datasource cũ, receipt/UI. Exit: T-06, T-07, T-09 pass; kiểm tra multi-device.
6. **Solo Arena, nạp xu và nguồn khác:** từng tính năng là milestone riêng sau khi rule sản phẩm tương ứng được duyệt; không dùng `PaymentService` mock làm bằng chứng. Exit: T-08, T-13/T-14 pass theo tính năng.
7. **Rollout:** exact Staging backup → migrate → test → giám sát/đối soát; chỉ đề xuất Production sau khi kiểm tra đầy đủ và có kế hoạch rollback. Không auto commit/push/deploy.

## 9. Quyết định sản phẩm còn thiếu (chặn triển khai nghiệp vụ liên quan)

| Quyết định | Vì sao phải chốt |
|---|---|
| Xu khởi tạo cho tài khoản mới có tiếp tục là 100 không; tài khoản cũ giữ số dư hiện tại thế nào? | Ảnh hưởng trực tiếp số dư và migration opening. |
| Hoạt động nào được xu; mức xu, quota/ngày, cooldown, múi giờ, điều kiện thu hồi? | COIN-02/T-12 không thể định lượng nếu thiếu. |
| Item nào bán bằng xu; giá, phiên bản giá, item mua lại, item miễn phí, refund/equip policy? | Quyết định atomic purchase và refund. |
| Hoàn xu toàn phần hay từng phần; item đã sử dụng được hoàn không? | Quyết định giới hạn tổng hoàn và xử lý inventory. |
| Solo Arena có cược xu thật không; mức cược, phí, thưởng, hòa, cancel, disconnect, gian lận? | Quyết định bảo toàn xu và chuyển trạng thái trận. |
| Có nạp xu bằng tiền thật không; nền tảng thanh toán và chính sách hoàn/chargeback? | Quyết định verifier và tính pháp lý/kinh doanh. |
| Khi offline có lưu ý định nhận thưởng không, và activity nào có bằng chứng đồng bộ đáng tin? | Quyết định outbox và UX pending. |
| Ai được điều chỉnh xu, giới hạn, quy trình duyệt và lưu audit bao lâu? | Quyết định quyền quản trị và vận hành. |

**Quy tắc mặc định khi chưa quyết định:** không phát, trừ, đặt cược, nạp hoặc hoàn xu từ client; chỉ đọc số dư hiện có của chính tài khoản và giữ các tính năng giao dịch chưa mở. Đây là trạng thái an toàn đề xuất, không tuyên bố rằng toàn bộ server hiện đã enforce các rule mục tiêu.
