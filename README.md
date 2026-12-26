# Bunly

<img src="assets/images/bunly_frog.png" alt="Cốm, gia sư ếch xanh của Bunly" width="124" align="right">

**Bunly giúp người Việt học ngữ pháp tiếng Nhật trình độ N5 và N4 từ những câu gặp hằng ngày.** Chụp một biển báo hoặc dán một câu tiếng Nhật, kiểm tra phần chữ nhận được, xem cách dùng bằng tiếng Việt rồi thử đặt câu trong tình huống khác với Cốm.

[Xem demo Android · 3 phút 56 giây](documents/demo/Bunly-LLM.mp4) · [Tải APK Android](https://github.com/bunly-app/bunly/releases/tag/android-0.5.0-preview.1) · [Kịch bản 90 giây](BUNLY-STATE.md#demo) · [Chạy từ mã nguồn](#chay-thu)

Video quay trên Galaxy A11 với [bản phát triển e26f081](https://github.com/bunly-app/bunly/commit/e26f081ba84d2d341cf47ba58e9e47e0f4808f2e) và phát nhanh 2×. Đoạn **00:15–00:30** ghi lại Cốm trả lời trực tuyến qua Supabase. Các phần còn lại dùng dữ liệu thử cục bộ.

Để xem theo 14 chương, lưu [video MP4](https://raw.githubusercontent.com/bunly-app/bunly/a9970ee7cb592beca9175912024bfe1aabe578c8/documents/demo/Bunly-LLM.mp4) và [trình phát HTML](documents/demo/Xem-Bunly-LLM.html) vào cùng thư mục rồi mở tệp HTML bằng Chrome hoặc Edge.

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

**Chọn đúng phiên bản**

- [APK 0.5.0-preview.1](BUNLY-STATE.md) lưu bài trên máy, có 10 mẫu kèm gia sư và dùng được trên Android API 24 trở lên có hỗ trợ `armeabi-v7a`.
- Mã nguồn hiện có 90 bài gia sư thử nghiệm, mỗi bài gồm một đề hướng dẫn và ba đề vận dụng. Nội dung đang chờ duyệt tiếng Nhật. World và AI trực tuyến cần cấu hình riêng.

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

### Thử Bunly World trên Android

Trong thị trấn Harumachi, bạn có thể gọi mì với Sumi rồi dùng lại mẫu `〜たい` để nói nơi muốn đến ở nhà ga. World dùng chung tiến độ với Cốm. Để mở thẻ **World** trong bản debug, dùng Node.js 22 trở lên và chạy từ thư mục gốc sau bước thiết lập Flutter.

```sh
npm ci
npm run world:build
flutter run --dart-define-from-file=config/demo.example.json --dart-define=BUNLY_WORLD_PREVIEW=true
```

Xem [hướng dẫn World](tool/world/README.md) để đóng gói cảnh Three.js và thử 7 địa điểm với 12 cư dân.

### Kết nối Supabase và AI

Khi cần thử tài khoản, hãy sao chép [connected.example.json](config/connected.example.json) thành `config/development.local.json`. Điền URL và khóa **publishable/anon** của môi trường thử. Với Android Emulator, Supabase trên máy phát triển thường có địa chỉ `http://10.0.2.2:54321`. Xem [thiết lập Supabase](documents/development/GETTING_STARTED.md#3-supabase-local) để khởi động dịch vụ và chọn địa chỉ phù hợp.

| Cấu hình | Khi bật |
| --- | --- |
| `APP_MODE=connected` | Dùng Supabase Auth và tải kho ngữ pháp từ máy chủ. |
| `BUNLY_SYNC_LEARNING=true` | Đồng bộ hồ sơ, mẫu đã lưu, ghi chú, trạng thái học và bài làm. |
| `BUNLY_ENABLE_CLOUD_ANALYSIS=true` | Cho phép gửi câu đã xác nhận để phân tích. Khi nộp bài, Cốm cũng có thể gửi câu trả lời và ngữ cảnh đến AI Coach. |

> **Trước khi chạy**, kiểm tra cả hai cờ. [Mã ứng dụng](lib/app/config.dart) mặc định tắt cả hai, nhưng tệp mẫu connected **bật AI và tắt đồng bộ**. Đặt cả hai thành `false` nếu chỉ thử đăng nhập và tra cứu. Chế độ demo luôn tắt cả hai.

```sh
flutter run --dart-define-from-file=config/development.local.json
```

AI trực tuyến cần các hàm [analyze-grammar](supabase/functions/analyze-grammar) và [ai-coach](supabase/functions/ai-coach) cùng [cấu hình máy chủ](config/functions.env.example). Chỉ đặt khóa nhà cung cấp AI và khóa quản trị Supabase ở máy chủ. Không đưa các khóa này vào ứng dụng hay Git.

## Kiến trúc và mã nguồn

Ứng dụng dùng **Flutter/Dart**, **Riverpod** để quản lý trạng thái và cung cấp phụ thuộc, **Drift/SQLite** để lưu trên máy và **Supabase Auth/PostgreSQL** cho chế độ kết nối.

| Thư mục | Nội dung |
| --- | --- |
| [lib/app](lib/app) | Cấu hình, điều hướng và cách ghép các thành phần trong [providers.dart](lib/app/providers.dart). |
| [lib/features](lib/features) | Mỗi tính năng gồm `presentation` cho giao diện, `domain` cho nghiệp vụ Dart và `data` cho các nguồn dữ liệu. Ví dụ, [lưu ghi chú](lib/features/learning/domain/save_note.dart) kiểm tra nội dung trước khi [ghi vào SQLite](lib/features/learning/data/local_learning_repository.dart). |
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

Có thể kiểm tra riêng logic AI và World với Node.js 22 trở lên.

```sh
node --test supabase/functions/tests/*.test.mjs
npm run world:test
```

Bộ [kiểm thử Flutter](test) chạy độc lập với Supabase. Xem [hướng dẫn môi trường và kiểm thử](documents/development/GETTING_STARTED.md) để chạy [kiểm thử kết nối](test_connected), [kiểm thử trên thiết bị](integration_test) và [kiểm thử RLS](supabase/tests/database) với Supabase cục bộ.

## Hỗ trợ và đóng góp

Nhóm [Bunly](https://github.com/bunly-app/bunly/graphs/contributors) duy trì dự án. Khi [báo lỗi](https://github.com/bunly-app/bunly/issues), hãy ghi phiên bản hoặc commit, thiết bị, chế độ chạy, các bước tái hiện và kết quả mong đợi. Với lỗi học liệu, gửi kèm mẫu ngữ pháp và câu ví dụ đã loại thông tin cá nhân.

Trước khi mở pull request, hãy đọc [quy ước dự án](AGENTS.md), chạy các kiểm thử liên quan và ghi rõ những gì chưa kiểm tra. Không đưa khóa bí mật, tài khoản thử hay cấu hình cục bộ vào Git.

- **Sản phẩm** · [Phạm vi và tiêu chí nghiệm thu](documents/planning/PRD-BUNLY-Full-Function-Baseline.md) · [Thiết kế Figma](https://www.figma.com/design/39hHCJ2CmxZNbe5NAUd6sA/Bunly?node-id=0-1)
- **Phát triển** · [Hướng dẫn bàn giao](documents/development/TEAM-HANDOFF-GUIDE.md) · [Hạ tầng](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md) · [Phân công](documents/planning/BASELINE-DELIVERY-OWNERSHIP.md)
- **Báo cáo theo mốc** · [Kiến trúc M2](documents/reports/Capstone-Report-2-Architecture.md) · [Kiểm chứng M2](documents/reports/M2-Verification-2026-10-29.md) · [AI và kiểm thử M3](documents/reports/Capstone-Report-3-AI-Testing.md)
