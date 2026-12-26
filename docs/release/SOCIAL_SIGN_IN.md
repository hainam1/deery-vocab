# Bật đăng nhập Google và Facebook

> Tình trạng 24/12/2026: máy chủ thật đã bật email và Google.
>
> - **Google:** xong phía Google (đã Publish) và phía Supabase; máy chủ chấp nhận cặp khóa. Còn thử đăng nhập bằng tài khoản thật.
> - **Facebook:** đã lưu biểu tượng, trang quyền riêng tư, cách xóa dữ liệu và địa chỉ nhận kết quả. Meta khóa nút Đăng cho tới khi hoàn tất mọi yêu cầu; còn chưa làm: kết nối và xác minh doanh nghiệp, gửi xét duyệt quyền `email` và `public_profile`. Chưa bật Facebook trong Supabase trước lúc đó, vì người lạ bấm vào sẽ gặp lỗi.

Địa chỉ nhận kết quả (dùng cho cả hai bên): `https://<mã-dự-án>.supabase.co/auth/v1/callback`

## Thử trên máy trước

1. Tạo khóa theo hai mục dưới, nhưng dán địa chỉ nhận kết quả `http://localhost:57421/auth/v1/callback`. Một client Google giữ được cả địa chỉ này và địa chỉ thật.
2. Dán khóa vào `.env.social` ở thư mục gốc (Git bỏ qua file này). Có thể chỉ điền một bên.
3. Chạy `powershell -ExecutionPolicy Bypass -File tool\enable_social_sign_in_local.ps1`. Thêm `-Undo` để trả lại như cũ.

Khi chưa Publish/Live, chỉ tài khoản có tên trong danh sách thử (Google: Test users; Facebook: App roles) đăng nhập được.

## Google

1. [Google Cloud Console](https://console.cloud.google.com/) → màn hình xin quyền OAuth: loại External, điền tên app, email hỗ trợ, rồi Publish.
2. Credentials → Create OAuth client ID → **Web application**. Dán địa chỉ nhận kết quả vào Authorized redirect URIs. App điện thoại cũng dùng client này.
3. Supabase → Authentication → Providers → Google: bật, dán Client ID và Client Secret.

## Facebook

1. [Meta for Developers](https://developers.facebook.com/) → tạo app, thêm Facebook Login.
2. Facebook Login → Settings → Valid OAuth Redirect URIs: dán địa chỉ nhận kết quả.
3. Xin quyền `email` và `public_profile`, điền chính sách riêng tư và cách xóa dữ liệu, rồi chuyển app sang Live. Khi chưa Live, chỉ người trong nhóm phát triển đăng nhập được.
4. Supabase → Authentication → Providers → Facebook: bật, dán App ID và App Secret.

5. Bật **Allow users without an email** ở cùng chỗ đó, sau khi chạy migration `20261224140000_allow_facebook_without_email.sql`. Facebook mở bằng số điện thoại không có email; tài khoản đó vẫn vào được, chỉ không có email trong hồ sơ.

## Địa chỉ quay về

Supabase → Authentication → URL Configuration → Redirect URLs: thêm địa chỉ web và `capyvocab://login-callback/`.

## Kiểm tra

1. Chạy migration `20261224130000_save_social_profiles.sql` và `20261224140000_allow_facebook_without_email.sql`. Thiếu nó, đăng nhập vẫn được nhưng tên là phần đầu email và không có ảnh.
2. Mở `https://<mã-dự-án>.supabase.co/auth/v1/settings` kèm khóa công khai: `google` và `facebook` phải là `true`.
3. Đăng nhập bằng tài khoản thật trên web và điện thoại, rồi xem `public.users`: phải có tên, ảnh, 100 xu và email (trừ Facebook không có email).

Client Secret và App Secret chỉ dán vào Supabase; không đưa vào app, Git hay chat.
