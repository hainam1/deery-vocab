# Deery Vocab — Project Status

> Last verified: 2026-12-24 trên Supabase cục bộ, Flutter Web, máy ảo Android và Production (deeryvocab.com); Staging và điện thoại thật chưa chạy. Chi tiết: [db_status.md](db_status.md). Bản web: [docs/web_sync_contract.md](docs/web_sync_contract.md)
> Phạm vi: trạng thái implementation hiện tại, khoảng trống và công việc tiếp
> theo. Code và test là nguồn sự thật khi có khác biệt.

Đã tích hợp source Home `664a7c9` (07/10/2026) vào trạng thái local của `interface`, giữ các sửa lỗi Chat/Friends/Library/Settings và backend audit ngày 01/10. Có luồng học hằng ngày, hai game ảnh, session offline, đồng bộ kết quả, thưởng xu vàng và leaderboard; xem [báo cáo đồng bộ](docs/github-home-sync-2026-10-07.md) và [Home](home.md). Lịch sử fast-forward bên dưới là checkpoint cũ.

Đã fast-forward `AI-scan` lên `b742ea4` và ghép lại Vilao làm gateway mặc định.
Giữ cấu trúc tài liệu local; lịch sử Database/Library từ GitHub nằm trong
[db_status.md](db_status.md). Chi tiết kiểm chứng và phần chưa deploy nằm trong
[docs/github-vilao-sync.md](docs/github-vilao-sync.md).

## Tổng quan

- Loại dự án: Flutter client cho Android, iOS và Web.
- Backend: Supabase Auth, PostgreSQL, Storage, Realtime và Edge Functions.
- Kiến trúc: feature-first, Riverpod và GoRouter.
- Mốc hiện tại: hoàn thiện vòng học từ vựng đầu tiên.
- Release-ready: chưa.

Luồng chạy được hiện tại:

```text
startup config + local onboarding cache
  -> email/password auth hoặc password recovery
  -> route guard đọc cache owner-scoped; refresh profile chạy nền
  -> onboarding 5 bước khi hồ sơ chưa hoàn tất
  -> home shell và bottom navigation
  -> chụp/chọn ảnh, AI Scan qua Vilao và render nhãn từ vựng
  -> SQLite Library, detail, Trash và consent-gated cloud sync
```

## Trạng thái chức năng

| Khu vực | Trạng thái | Hiện có | Còn thiếu chính |
| --- | --- | --- | --- |
| Bootstrap | Đã test local | Nạp config, cache onboarding; không chặn startup bởi health check mạng | Kiểm thử bản ghép trên thiết bị thật |
| Auth email/password | Hoạt động; hard gate mới pending | Đăng ký, xác nhận email, đăng nhập, ghi nhớ email, đăng xuất | Gửi lại xác nhận, đổi email đã xác nhận và khóa tài nguyên trước xác nhận |
| Đăng nhập Google/Facebook | Google thật đã thử trên máy chủ cục bộ; Facebook thật chưa thử xong | Nút thật, quay về app/web, lưu tên và ảnh vào hồ sơ, gộp với tài khoản cùng email; Facebook không có email vẫn vào được | Bật nhà cung cấp trên máy chủ ([hướng dẫn](docs/release/SOCIAL_SIGN_IN.md)), migration |
| Password recovery | Hoạt động | Gửi email, callback/deep link, đặt mật khẩu mới, kết thúc recovery session | Kiểm thử thủ công trên từng domain/thiết bị production |
| Route guard | Đã test local | Session và onboarding cache owner-scoped, refresh nền | Khôi phục intended route sau đăng nhập |
| Onboarding | Hoạt động; SMS quốc tế pending | Wizard 5 bước, validation, kiểm tra username/phone Việt Nam, RPC lưu nguyên tử | Chọn quốc gia, SMS thật, chỉ hoàn tất sau xác nhận và migration số quốc tế |
| Hướng dẫn người mới | Đã lên web (27/12/2026) | Thẻ 3 bước trên Home, ảnh mẫu, nút Học ngay sau khi quét, nút "?" mở hướng dẫn 5 trang, xem [home.md](home.md) | Thử trên điện thoại thật; đo tỷ lệ người mới qua từng bước |
| Home | Bản đồ thu gọn ba ngày và mở rộng được: đang chạy trên web từ 26/12/2026 | Flashcard, Lớp học, nhiệm vụ hôm nay, bản đồ thu gọn được, Góc vui, Đấu trường; bảng xếp hạng nằm ở trang Bạn bè | Nghiệm thu thiết bị/backend bản tích hợp |
| AI Scan | Đã test local, chờ deploy bản ghép | Vilao mặc định, auth/entitlement, circuit breaker, ledger, overlay và persistence native; mỗi ngày 10 ảnh, 50 ảnh khi có Deery Pro (đang chạy từ 25/12/2026) | Live scan bản ghép, TTS, Web scan durability |
| Storage album | Đã test local | SQLite Library, detail, Trash, media recovery; đồng bộ ảnh và album web ↔ app khi người dùng đồng ý, ảnh WebP nhỏ, dọn dung lượng máy; 24/12 làm lại giao diện theo design system, thẻ Album có ảnh bìa ghép | Web scan durability; kiểm thử thiết bị bản ghép |
| Settings | Một phần | Profile, đăng xuất, Cloud Backup consent/backfill; đã sửa Material regression | Đổi/xác nhận email và SĐT; hai công tắc chỉ cho bạn bè xem liên hệ; theme/thanh toán |
| Friends | Tìm theo tên hoặc username; đang chạy trên web từ 25/12/2026. Chấm trạng thái online: đang chạy trên web từ 26/12/2026 (migration `20261228110000`) | Tìm theo tên hoặc username (không cần dấu), chọn khi nhiều người trùng tên, username của mình trong hộp Thêm bạn, request/accept/reject, owner-scoped cache, Realtime invalidation, accepted list, liên hệ và Chat handoff; 24/12 nối lại phần trả lời lời mời vào màn Bạn bè và làm lại giao diện theo design system | Thêm đọc liên hệ được chủ tài khoản cho phép chỉ giữa bạn bè đã chấp nhận |
| Cửa hàng và thú cưng | Đã test local | 243 vật phẩm trong danh mục cửa hàng (có đủ 12 con giáp), ưu đãi mỗi ngày, 34 bộ sưu tập, 33 nền bản đồ học tập, thử đồ, mua, mặc, lịch sử xu; thú cưng hiện ở Home và Đấu trường | Migration lên Staging/Production |
| Nhiệm vụ | Đã test local | Hằng ngày, hằng tuần, Hành trình 9 chương với 45 chặng, thành tựu; xem trước avatar ở chương khóa, nhận 12 avatar qua thử thách phụ và dùng ngay | Migration lên Staging/Production |
| Đấu trường | Đang chạy trên web với 11 ngôn ngữ, 4 mức và mức trộn từ 25/12/2026, kể cả trò Đúng hay Sai và phần sửa mời lại; hai người đấu cùng lúc: đang chạy trên web từ 26/12/2026 | Sáu trò (đố nghĩa, đúng hay sai, ghép cặp, xếp chữ, chữ còn thiếu, nghe chọn từ), hộp chọn trò ở Trang chủ, đấu tập với máy, thách đấu bạn bè có cược, 4 kỹ năng, xem lại từ; chọn ngôn ngữ và mức; hai người thấy cùng một câu và trả lời cùng lúc: phòng chờ cho người mời, lời mời hiện giữa màn hình (3 phút, không nằm trong Thông báo), rời trận là trận kết thúc, thả biểu cảm sau trận | Migration `20261228100000` lên Production cùng lúc với bản web mới, rồi app; giọng đọc chuẩn cho trò nghe (dòng dưới) |
| Đấu trường chỉ để vui (bỏ đặt cược) | Đã test local, chưa đưa lên web (27/12/2026) | Không cược, không thưởng khi thắng hòa thua; nhiệm vụ giữ nguyên | Migration `20261230100000` lên Production rồi mới đưa web |
| Đọc từ thành tiếng | Đang chạy trên web từ 25/12/2026 | Đấu trường nghe chọn từ, nút loa cạnh mỗi từ trong bài đã lưu, flashcard; từ trong ảnh được chuẩn bị giọng ở chế độ nền; mỗi từ thu một lần cho mọi máy, nghe lại không tính lượt; giọng của máy chỉ để dự phòng | Migration `20261225170000`, khóa `GOOGLE_TTS_KEY` trên máy chủ, function `word-audio`, thu kho từ Đấu trường; thử trên điện thoại thật |
| Từ của tôi | Đang chạy trên web từ 25/12/2026 | Danh sách mọi từ trong album, tìm kiếm, sắp xếp, lọc ngôn ngữ; luyện bằng flashcard và sáu trò Đấu trường ngay trên máy, không tốn xu ([chi tiết](docs/my_words.md)) | Thử trên điện thoại thật |
| Flashcard | Đang chạy trên web từ 25/12/2026 | Từ của mình, từ của một ảnh hoặc kho từ điển theo mức; nghe đọc, nghĩa, câu ví dụ Tatoeba; ôn lại từ chưa nhớ ([chi tiết](docs/flashcards.md)) | Migration `20261225180000`, `20261225190000`; nhắc ôn theo ngày |
| Số nhiều và cụm từ hoạt động | Đang chạy trên web từ 25/12/2026 | Ảnh quét, album, thẻ từ, flashcard, game điền chữ và mọi game đấu trường hiện số nhiều của danh từ (7 ngôn ngữ, tiếng Đức kèm `die`); ảnh có hoạt động thêm 1–3 cụm từ như "Fahrrad fahren" | Migration `20261225210000`, `20261225220000`; function `gemini-vision-scan`; ảnh quét trước đó chỉ có số nhiều trong flashcard |
| Góc vui | Đã test local | Đố vui con giáp, thách đấu bằng link không cần tài khoản, thẻ ảnh, nuôi chung thú cưng, săn từ mỗi ngày, đại chiến lớp (dùng chung lớp học và mã mời, migration `20261227100000` đã lên Production 25/12/2026), tổng kết tháng; chia sẻ thành ảnh | Migration; địa chỉ web khi build app (`PUBLIC_WEB_URL`); thử chia sẻ trên điện thoại thật |
| Ảnh đại diện | Đã test local | Chọn thú cưng làm ảnh, hoặc dùng ảnh Google/Facebook | Migration lên Staging/Production |
| Mã quà | Đang chạy trên web | Cài đặt → Nhập mã quà: nhận xu hoặc ngày Deery Pro; mã tạo trong trang quản trị; quà tặng riêng một người chờ trong Thông báo tới khi bấm Nhận quà (90 ngày) | Đổi một mã thật trên Production |
| Trang quản trị | Đang chạy trên web | 13 trang: tổng quan, đang hoạt động, người dùng, quét ảnh AI, xu, học tập, góp ý, báo cáo, tin gửi mọi người, mã quà, lỗi ứng dụng, máy chủ, nhật ký; máy chủ kiểm tra quyền ở mọi lần gọi | Không |
| Màu chữ | Đang chạy trên web từ 25/12/2026 | Chữ đọc được trên mọi nền, đo trên mọi màn hình; app luôn dùng giao diện sáng kể cả khi máy để chế độ tối | Không |
| Trang web deeryvocab.com | Đang chạy từ 24/12/2026 | Cấu hình Cloudflare đã chạy thử trên máy ([hướng dẫn](deploy/cloudflare/README.md)), header bảo mật, icon con nai, màn chờ khi tải, trang quyền riêng tư `/privacy` | Thử trên điện thoại thật; thử đăng nhập Google bằng tài khoản thật; Meta xét duyệt Facebook |
| Thông báo | Đã test local; nhắc học đã thử trên Android giả lập | Chuông, danh sách, cập nhật tức thì; nhắc học mỗi ngày ngoài màn hình (Android, iPhone chưa thử), đổi giờ trong Cài đặt | Báo lời mời, thách đấu và tin nhắn khi app đóng: cần Firebase Cloud Messaging |
| Ngôn ngữ | Đã test local | Giao diện Việt hoặc Anh; học 13 ngôn ngữ, quét ảnh trả từ theo ngôn ngữ đã chọn, kèm mạo từ hoặc giống của từ (Đức, Pháp, Tây Ban Nha, Ý, Bồ Đào Nha, Nga) và đúng bộ chữ | Không |
| Mini-games | Đã test local | Một game điền chữ theo ảnh (game nối từ theo ảnh đã bỏ 25/12, để chỗ cho game sau), session SQLite, mastery và result sync | Nghiệm thu bản tích hợp |
| Chat | Có implementation local; dịch đang tắt | Hộp thư, correction, ảnh Album và offline outbox (24/12: gửi đúng thứ tự gõ sau khi mất mạng); 25/12: tin tới trong dưới 1 giây kể cả khi lịch sử dài, đã đọc đồng bộ giữa các máy, Enter để gửi | Migration `20261225110000` rồi đăng web; hủy kết bạn và chặn; thông báo khi app đóng; các backend audit gate còn lại |
| Payment | Chưa tích hợp | Entitlement/gói hiện gắn theo tài khoản và ngày hết hạn | SDK/webhook; lịch sử liên hệ/ưu đãi; giữ gói hiện tại khi đổi và dùng liên hệ mới ở lần gia hạn |

Chi tiết implementation của AI Scan nằm trong
[docs/scan-feature.md](docs/scan-feature.md).
Chi tiết Friends MVP, giới hạn rollout và bằng chứng F1–F6 nằm trong
[friend.md](friend.md).
Kế hoạch đã duyệt cho xác nhận email/SMS quốc tế, quyền hiển thị liên hệ và giữ
gói/ưu đãi khi đổi liên hệ nằm trong
[auth.md](auth.md).

## Route hiện tại

| Route | Vai trò |
| --- | --- |
| `/auth` | Đăng ký/đăng nhập và yêu cầu password recovery |
| `/reset-password` | Đặt mật khẩu mới trong recovery session |
| `/onboarding` | Hồ sơ 5 bước bắt buộc |
| `/home` | Home shell |
| `/storage` | Library album, detail và Trash từ SQLite |
| `/scan` | AI Scan bottom sheet |
| `/scan-overlay` | Màn kết quả riêng, không phải flow mặc định |
| `/solo-arena`, `/solo-arena/:matchId` | Sảnh đấu và trận đấu |
| `/pet-shop` | Cửa hàng |
| `/quests` | Nhiệm vụ |
| `/notifications` | Thông báo |
| `/quiz` | Đố vui con giáp, không cần đăng nhập |
| `/c/:code` | Chơi thử thách từ link, không cần đăng nhập |
| `/challenge` | Tạo link thách đấu và xem link gần đây |
| `/word-card` | Thẻ từ vựng để chia sẻ |
| `/flashcards` | Flashcard; `?photo=<id>` cho từ của một ảnh |
| `/duo` | Nuôi chung thú cưng |
| `/hunt` | Săn từ mỗi ngày |
| `/class` | Đại chiến lớp |
| `/recap` | Tổng kết tháng |
| `/avatar` | Chọn ảnh đại diện từ thú cưng đã có và avatar nhận trong Hành trình |
| `/friends` | Quản lý lời mời, danh sách bạn bè và Chat handoff; chỉ mở trên exact Staging hoặc máy chủ cục bộ |
| `/settings` | Cài đặt và đăng xuất |
| `/admin`, `/admin/:tab` | Trang quản trị, chỉ cho email trong `private.admin_emails` |

## Backend và dữ liệu

- Flutter chỉ chứa Supabase URL và public/publishable key.
- Hai migration Friends `20260922120000` và `20260923120000` khớp exact
  Staging qua kiểm tra read-only ngày 2026-09-24;
  đây là đối chiếu history, không thay thế kiểm chứng toàn bộ schema/RLS runtime.
- Thay đổi database mới phải được ghi bằng migration trong
  `supabase/migrations/`.
- `GEMINI_API_KEY` và service-role key chỉ thuộc môi trường Edge Function.
- AI Scan gọi `supabase/functions/gemini-vision-scan` thay vì gọi Gemini trực
  tiếp từ Flutter.
- Kết quả scan dùng SQLite trên native và bộ nhớ tạm trên Web.

## Ưu tiên tiếp theo

### P0 — Trước khi release

1. Thực hiện plan A0–A6 cho xác nhận email, SMS quốc tế, đổi liên hệ, quyền hiển
   thị với bạn bè và giữ gói/ưu đãi; không rollout trước live Staging gate.
2. Chạy acceptance test production cho đăng ký, xác nhận email, đăng nhập và
   password recovery trên Android, iOS và Web.
3. Audit RLS, Storage policy, trigger, grant và cấu hình JWT của Edge Function.
4. Hoàn thiện lesson map, một hoạt động từ vựng và lưu tiến trình để tạo vòng
   học đầu tiên có giá trị sử dụng thực.

### P1 — Sau vòng học đầu tiên

1. Kiểm thử album/lifecycle trên thiết bị với bản ghép mới; hoàn thiện Web durability.
2. Chốt một UX kết quả Scan duy nhất: inline hoặc route `/scan-overlay`.
3. Nối TTS/accessibility cho label và kiểm thử camera trên thiết bị thật.
4. Hoàn thiện Settings/theme rồi mới mở rộng sang social, shop và game.
5. Chuẩn hóa tên sản phẩm còn sót giữa `Capy`, `Deer` và `Deery` trong code.

## Verification snapshot

Đã chạy ngày 2026-12-24, trước khi đưa lên Production:

```text
flutter analyze lib test -> không có error hay warning
flutter test -> 1210 passed, 1 skipped
deno test: gemini-vision-scan 106 passed, send-feedback 8 passed
SQL: admin_console 56, gift_codes 20, scan_quota 16 mục đạt
flutter build web --release --wasm -> thành công
```

Chưa kiểm tra: iPhone và điện thoại Android thật với bản web mới.

Lần chạy cũ ngày 2026-09-12:

```text
flutter analyze
  -> No issues found

flutter test
  -> 390 passed, 1 opt-in live Staging test skipped

deno test --config supabase/functions/gemini-vision-scan/deno.json --node-modules-dir=auto --allow-env supabase/functions/gemini-vision-scan
  -> 82 passed (gồm mock integration qua handler thực)

flutter build web --no-pub
flutter build apk --debug --no-pub
  -> cả hai build thành công; xem báo cáo để biết warnings
```

Chưa được xác minh trong đợt này:

- Deploy Edge Function mới và live Vilao scan.
- Build iOS (máy Windows).
- Auth, email, camera và AI Scan trên môi trường production/thiết bị thật.

## Điểm vào quan trọng

- Bootstrap: `lib/main.dart`
- App root: `lib/app.dart`
- Routing/Auth guard: `lib/core/routes/app_router.dart`
- Supabase wrapper: `lib/core/services/supabase_service.dart`
- Auth: `lib/features/auth/`
- Onboarding: `lib/features/onboarding/`
- AI Scan orchestration: `lib/features/ai_scan/`
- Overlay geometry: `lib/features/vocab_scan/`
- Database: `supabase/migrations/` và `supabase/schema/`

Kiến trúc ổn định và quy tắc ownership được mô tả trong
[docs/architecture.md](docs/architecture.md).
