# Bunly

<img src="assets/images/bunly_frog.png" alt="Cốm, gia sư ếch xanh của Bunly" width="124" align="right">

**Bunly giúp người Việt học ngữ pháp tiếng Nhật trình độ N5 và N4 từ những câu gặp hằng ngày.** Chụp một biển báo hoặc dán một câu tiếng Nhật, kiểm tra phần chữ nhận được, xem cách dùng bằng tiếng Việt rồi thử đặt câu trong tình huống khác với Cốm.

[Tải APK Android](https://github.com/bunly-app/bunly/releases/tag/android-0.5.0-preview.1) · [Kịch bản 90 giây](BUNLY-STATE.md#demo) · [Chạy từ mã nguồn](#chay-thu)

## Học thử một mẫu với Cốm

1. Trong **Học**, tìm `〜たい` (muốn làm gì) và mở bài đặt câu với Cốm.
2. Nhập `映画を見ますたいです。` để xem gợi ý sửa lỗi. Bỏ `ます` trước `たい` và thử lại với `映画を見たいです。` (Tôi muốn xem phim).
3. Khi Cốm chuyển sang quán ăn, tự trả lời `うどんを食べたいです。` (Tôi muốn ăn mì udon). Nếu đã xem câu mẫu, hãy thử đề mới để được ghi nhận **Đã vận dụng**.

Bạn cũng có thể vào **Học → Kho ngữ pháp → Quét / nhập câu tiếng Nhật**, dán `写真を撮ってもいいですか。` (Tôi chụp ảnh được không?), tìm mẫu `〜てもいい` và lưu câu làm ghi chú. Mở **Sổ học** để xem lại.

## Có gì trong Bunly?

| Chức năng | Cách sử dụng |
| --- | --- |
| Kho ngữ pháp | Tìm theo mẫu hoặc nghĩa tiếng Việt, lọc theo cấp. [Kho đi kèm](assets/data/grammar.json) có 45 mẫu N5, 45 mẫu N4 và 168 ví dụ Nhật – Việt. |
| Hành trình Phú Sĩ | Mỗi cấp có 5 chặng, mỗi chặng 9 bài. Cốm hướng dẫn đặt câu rồi đổi bối cảnh để người học tự vận dụng. |
| Đọc và nhập câu | ML Kit đọc chữ Nhật trong ảnh. Khoanh một chữ in để CNN gợi ý cách sửa. Trên Android, có thể nhập bằng nét viết hoặc giọng nói khi gói tiếng Nhật đã sẵn sàng. |
| Luyện và ôn | [180 câu luyện](assets/data/practice_questions.json) gồm 90 trắc nghiệm và 90 điền khuyết. Ôn lại theo các mốc 1, 3, 7, 14 và 30 ngày. |
| Sổ học và Tiến độ | Lưu mẫu, ghi chú và xem lỗi cũ. Tỉ lệ đúng tính trên lượt trả lời độc lập đầu tiên, tách riêng các lần thử lại. |

**Chọn đúng phiên bản.** [APK 0.5.0-preview.1](BUNLY-STATE.md) là bản thử lưu trên máy cho Android API 24 trở lên có hỗ trợ `armeabi-v7a`. Bản này có 10 mẫu kèm gia sư. Mã nguồn hiện có 90 bài gia sư thử nghiệm, mỗi bài gồm một đề hướng dẫn và ba đề vận dụng. Nội dung đang chờ duyệt tiếng Nhật. Các hướng dẫn bên dưới tập trung vào Android.

<a id="chay-thu"></a>

## Chạy từ mã nguồn

Chuẩn bị [Flutter 3.35.7](.flutter-version), Android SDK, JDK 17 và một điện thoại hoặc máy ảo Android. Chế độ demo dùng học liệu đóng gói và SQLite, không cần tài khoản Supabase hay Docker.

```sh
git clone https://github.com/bunly-app/bunly.git
cd bunly
flutter doctor
flutter pub get --enforce-lockfile
flutter devices
flutter run --dart-define-from-file=config/demo.example.json
```

Nếu có nhiều thiết bị, thêm `-d <device-id>` vào lệnh `flutter run`. Ứng dụng sẽ mở thẻ **Học**. Bạn có thể gõ câu nếu chưa cấp quyền camera hoặc micro. Lần đầu dùng nhận nét viết hoặc giọng Nhật có thể cần tải gói dữ liệu.

Bản debug bật sẵn gia sư. Khi tạo bản release thử nghiệm, thêm `--dart-define=BUNLY_TUTOR_PREVIEW=true` để bật các bài của Cốm.

## Kiến trúc và mã nguồn

Ứng dụng dùng **Flutter/Dart**, **Riverpod** để quản lý trạng thái và cung cấp phụ thuộc, **Drift/SQLite** để lưu trên máy và **Supabase Auth/PostgreSQL** cho chế độ kết nối.

| Thư mục | Nội dung |
| --- | --- |
| [lib/app](lib/app) | Cấu hình, điều hướng và cách ghép các thành phần trong [providers.dart](lib/app/providers.dart). |
| [lib/features](lib/features) | Mỗi tính năng gồm `presentation` cho giao diện, `domain` cho nghiệp vụ Dart và `data` cho các nguồn dữ liệu. |
| [lib/core/database](lib/core/database) | Bảng Drift, bộ nhớ đệm, dữ liệu cá nhân và hàng chờ đồng bộ. |
| [supabase](supabase) | Migration PostgreSQL, dữ liệu khởi tạo, chính sách truy cập theo hàng (RLS), Edge Functions và kiểm thử. |
| [tool/ocr](tool/ocr) | Chuẩn bị dữ liệu, huấn luyện và đánh giá mô hình gợi ý một chữ in. Xem [nguồn dữ liệu](assets/ocr/CREDITS.md). |

## Kiểm thử

Chạy các lệnh sau từ thư mục gốc sau khi tải phụ thuộc Flutter.

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_connected
flutter analyze --no-pub
flutter test --no-pub
```

Bộ [kiểm thử Flutter](test) chạy độc lập với Supabase. Xem [hướng dẫn môi trường và kiểm thử](documents/development/GETTING_STARTED.md) để chạy [kiểm thử kết nối](test_connected), [kiểm thử trên thiết bị](integration_test) và [kiểm thử RLS](supabase/tests/database) với Supabase cục bộ.

## Hỗ trợ và đóng góp

Nhóm [Bunly](https://github.com/bunly-app/bunly/graphs/contributors) duy trì dự án. Khi [báo lỗi](https://github.com/bunly-app/bunly/issues), hãy ghi phiên bản hoặc commit, thiết bị, chế độ chạy, các bước tái hiện và kết quả mong đợi. Với lỗi học liệu, gửi kèm mẫu ngữ pháp và câu ví dụ đã loại thông tin cá nhân.

Trước khi mở pull request, hãy đọc [quy ước dự án](AGENTS.md), chạy các kiểm thử liên quan và ghi rõ những gì chưa kiểm tra. Không đưa khóa bí mật, tài khoản thử hay cấu hình cục bộ vào Git.

- **Sản phẩm** · [Phạm vi và tiêu chí nghiệm thu](documents/planning/PRD-BUNLY-Full-Function-Baseline.md) · [Thiết kế Figma](https://www.figma.com/design/39hHCJ2CmxZNbe5NAUd6sA/Bunly?node-id=0-1)
- **Phát triển** · [Hướng dẫn bàn giao](documents/development/TEAM-HANDOFF-GUIDE.md) · [Hạ tầng](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md) · [Phân công](documents/planning/BASELINE-DELIVERY-OWNERSHIP.md)
- **Báo cáo theo mốc** · [Kiến trúc M2](documents/reports/Capstone-Report-2-Architecture.md) · [Kiểm chứng M2](documents/reports/M2-Verification-2026-10-29.md) · [AI và kiểm thử M3](documents/reports/Capstone-Report-3-AI-Testing.md)
