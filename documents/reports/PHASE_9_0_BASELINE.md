# Bunly · Giai đoạn 9.0 · Mốc trước khi sửa

**Ngày 20/12/2026 · Nhánh `feat/product_improvement_stage9` · Mã ứng dụng được kiểm thử [af18e98](https://github.com/bunly-app/bunly/commit/af18e98586e88811b0d3b7a6d20d856e29de470f)**

Đã chụp mốc theo [đặc tả 9.0](../../PHASE_9_SPEC.md#L41). Các bài test hiện có và bản dựng Android demo đạt. Bộ đo độc lập ghi nhận nút mô phỏng xuất hiện cả khi bật cờ connected, hai lần chạm có thể gọi xử lý xung đột hai lần và AI vẫn nhận thao tác khi hết lượt. **Chưa triển khai 9.1. Chưa nghiệm thu connected hoặc phát hành.**

[Roadmap](../../PRODUCT_IMPROVEMENT_ROADMAP.md) · [Ma trận file và kiểm thử](../../PHASE_9_SPEC.md#files) · [Hướng dẫn môi trường](../development/GETTING_STARTED.md#L100) · [Ma trận hạ tầng](../development/INFRASTRUCTURE-SETUP-MATRIX.md)

## 1. Git và môi trường

- Nhánh nguồn `feat/ui-ux-update` và bản trên origin cùng ở `af18e98586e88811b0d3b7a6d20d856e29de470f`. Nhánh `dev` trên origin ở `d232693`. Tạo nhánh mới từ bản UI để giữ cả hai sửa đổi của integration test.
- Trước khi chụp mốc, không có thay đổi trên file được theo dõi hoặc đã stage. Hai file có sẵn chưa được theo dõi là `PHASE_9_SPEC.md` và `PRODUCT_IMPROVEMENT_ROADMAP.md`. Đưa nguyên hai tài liệu vào nhánh cùng biên bản và chín ảnh. Không sửa mã ứng dụng, test trong repo, dependency, cấu hình hay PRD.
- Windows, Flutter **3.35.7** stable theo [SDK pin](../../.flutter-version), Dart 3.9.2. Đặt SDK đã ghim lên đầu PATH trong tiến trình kiểm tra vì bản mặc định là 3.47.5. Không đổi cấu hình chung.
- Máy ảo Android tạm `medium_phone`, Android 16 API 36, 1080 × 2400 px, mật độ thử 480 dpi, 360 × 800 dp, cỡ chữ 1,0, giao diện sáng. Dùng `-read-only -no-snapshot`. Máy ảo đã đóng sau khi kiểm tra.

## 2. Kết quả chạy tại mốc này

| Kiểm tra | Kết quả | Giới hạn |
|---|---|---|
| Git và định dạng | `git diff --check` và kiểm tra staged ban đầu sạch. 105 file Dart, 0 thay đổi. | Kiểm tra định dạng không ghi lại nguồn. |
| Phân tích tĩnh | `No issues found` | Không thay thế kiểm tra thiết bị. |
| Flutter test mặc định | **100/100**, 26 giây theo Flutter, mã thoát 0 | Có cảnh báo Drift. Không bao gồm hai suite connected hoặc bài Android. |
| [Android demo](../../integration_test/m2_demo_test.dart) | **1/1**, 28 giây theo Flutter sau build/cài, mã thoát 0 | Asset và SQLite trên máy ảo. Lưu hồ sơ, tra cứu, lưu mẫu, chọn Đang học, tạo/sửa ghi chú, xác nhận SQLite và lọc mẫu đã lưu. Nhập bằng bộ nhập thử Flutter. |
| APK demo debug | Build lại thành công sau bài Android, mã thoát 0 | SHA-256 `43440D67B9D32C20AF5539C15AD78D3CE4F36D26AF218AE1E2D263BD2BD8853B`. Không phải release. |
| Kiểm tra cấu trúc B0 | Đạt 12 mẫu nháp, 24 câu, 10 ca phân tích, 4 ca đồng bộ và fixture ôn tập/hạn mức | Chỉ kiểm tra dữ liệu mẫu B0. |
| Đo UI bổ sung | 11 ca quan sát hoàn tất, 9 ảnh. Hai phép đo A05 cùng dưới chuẩn. | Không cộng vào 100 test. Bộ đo hoàn tất chỉ có nghĩa đã thu được kết quả. |

**Cảnh báo cần theo dõi.** Drift báo tạo nhiều `AppDatabase`, có dấu vết qua [providers.dart](../../lib/app/providers.dart#L117) và [app_database.dart](../../lib/core/database/app_database.dart#L114). Đã gặp ở GĐ8. Chưa chứng minh mất dữ liệu. Đề xuất Ánh kiểm tra vòng đời database của bộ test và việc dùng chung QueryExecutor. Khi dựng bài Android, công cụ đọc XML SDK tới v3 gặp metadata v4. Đề xuất Hoàng đối chiếu công cụ Android trước lượt build tiếp theo. Cả hai cảnh báo được giữ nguyên.

## 3. Bằng chứng trước sửa

Chín ảnh dưới đây là ảnh render từ **widget Flutter với dữ liệu cô lập**. Không có thông tin người dùng thật, tài khoản Supabase hay yêu cầu Cloud. Kích thước logic 360 × 800 dp, ảnh 720 × 1600 px, dùng Roboto, Noto Sans JP và Material Icons trong bộ chụp. Hệ số ảnh 2 chỉ phục vụ xuất PNG. Hai phép đo trợ năng chạy riêng trước khi nạp font ảnh.

| Gói | Cách tái hiện | Kết quả quan sát và điểm để so sau sửa |
|---|---|---|
| 9.1 · High | [Sổ học demo](phase-9-0/notebook.png) và [cờ connected với kho thử](phase-9-0/notebook-connected-stub.png). Dùng một ghi chú chưa xung đột và đối tượng thử triển khai kiểu `LocalLearningRepository`. Mở Ghi chú (1). | Tìm thấy đúng một nút mô phỏng ở mỗi cấu hình. **Không bấm nút mô phỏng.** [Điều kiện hiển thị](../../lib/features/learning/presentation/notebook_screen.dart#L587) chưa xét chế độ. [Hàm mô phỏng](../../lib/features/learning/data/local_learning_repository.dart#L313) có thể thay hàng đợi của ghi chú. Kiểm tra lại cả khả năng kích hoạt và tính nguyên vẹn hàng đợi ở 9.1. |
| 9.2 · High | [Hai bản ghi chú](phase-9-0/conflict.png) được cấp trực tiếp cho provider ở demo. Giữ Future xử lý chưa hoàn tất, chạm “Giữ bản trên máy” hai lần cách nhau 60 ms. | Ghi nhận **2 lần gọi** vào kho thử. Mục tiêu là 1. Không đủ cơ sở kết luận có hai lần ghi thật. [Hai nút hiện gọi trực tiếp](../../lib/features/learning/presentation/notebook_screen.dart#L707). |
| 9.3 · High | Đối chiếu [worker](../../lib/features/learning/data/learning_sync.dart#L151), [lưu revision](../../lib/features/learning/data/local_learning_repository.dart#L258), [RPC](../../supabase/migrations/20261109213000_baseline_practice_review_sync.sql#L331) và [test đồng bộ](../../test/data/learning_sync_test.dart#L244). | Worker đọc trước rồi gọi upsert, có chỗ đặt revision bằng 1. Bộ test cục bộ có ca xung đột với remote giả. Khoảng trống khi hai thiết bị ghi đồng thời là rủi ro đọc từ source, chưa tái hiện trên server. |
| 9.4 · High | [Xác nhận câu, quota 0](phase-9-0/quota-zero.png). Cấu hình giả lập có quyền, đã dùng 5/5, câu hợp lệ 14 ký tự. Đếm số gọi `analyze` trước và sau khi chạm AI một lần. | Trên máy đứng trước AI. Trước chạm 0 lần, sau chạm **1 lần** vào kho thử. Đích sau sửa là 0 yêu cầu mới, vẫn kiểm tra lại được ID cũ khi phù hợp. Chưa đo trừ lượt trên máy chủ. |
| 9.5 · Medium | [Hôm nay có lịch đến hạn](phase-9-0/today-due.png). Dùng demo, hồ sơ N4, một lịch đến hạn với `isTentative=false`. | Hiện “Máy chủ đã xác nhận lịch ôn.” cùng nhãn demo. [Nguồn cục bộ](../../lib/features/practice/data/local_practice_storage_repository.dart#L186) có thể tạo giá trị này. Cần phân biệt chế độ khi hiển thị. |
| 9.6 · A05 | [Sáng](phase-9-0/a05-light.png) và [tối](phase-9-0/a05-dark.png), preview email thử. Chạy `androidTapTargetGuideline` với theme dự án và font test mặc định, cỡ chữ 1,0. | Vùng ngữ nghĩa nhấn giữ **238 × 40 dp ở cả hai theme**, thiếu 8 dp chiều cao so với 48 dp. Không dùng kích thước PNG hoặc hộp chữ với font ảnh để thay số đo này. |
| 9.6 · H05 | [Lỗi đọc](phase-9-0/notes-error.png). Provider ghi chú của mẫu trả lỗi. Cuộn đến phần ghi chú. | Có thông báo mở lại mẫu, không có nút “Thử tải lại”. Cần xác minh giữ nháp khi có nút mới. |
| 9.6 · I01 | [Chọn ví dụ](phase-9-0/example.png). Hiện ba ví dụ đầu kho, cuộn tới câu thứ ba rồi chọn câu đầu. | Đã điền câu và có dấu chọn. Chỉ thấy phần cuối nội dung trong ô nhập. Cần đưa cả vùng soạn vào tầm nhìn. |
| 9.7 · Kiểm thử thực tế | Bài demo chạy riêng trên Android. Dùng kết quả ở mục 2 để so trước/sau. | Chưa chạy lại toàn bộ hành trình thủ công và các tổ hợp thiết bị của 9.7. Không suy rộng từ bài demo. |

Lần thiết lập đầu của bộ đo ngoài repo có lỗi giải phóng `SemanticsHandle` và phông chữ thử hiển thị thiếu. Đã điều chỉnh bộ đo tạm, chạy lại và dùng kết quả lượt cuối. Không sửa hoặc bỏ qua test ứng dụng.

## 4. Phần chưa kiểm chứng

Phân công dưới đây là đề xuất theo [vai trò của nhóm](../planning/BASELINE-DELIVERY-OWNERSHIP.md), chưa giao việc ra ngoài.

| Thiếu bằng chứng | Lý do và bước kiểm chứng | Đầu mối đề xuất |
|---|---|---|
| [Auth/API](../../test_connected/m2_connected_test.dart), [Android connected](../../integration_test/m2_connected_test.dart), A/B và hai máy | Thiếu cấu hình thử local và chưa xác nhận cặp tài khoản, thiết bị thứ hai. Hoàn tất 9.1 trước UAT có ghi dữ liệu. Kiểm tra riêng hai thiết bị cùng tài khoản và cách ly hai tài khoản. | Hoàng chuẩn bị môi trường, Ánh kiểm tra RPC và dữ liệu |
| Quota thật, timeout, offline và kiểm tra lại cùng ID | Lượt này dùng kho thử, chưa có đích AI thử được xác nhận và nguồn nhận biết mạng độc lập. Kiểm tra sổ lượt và ID ở 9.4. | Hoàng và Ánh |
| Quyền camera/micro, email, liên kết mở app, IME Nhật, TalkBack, release và nền tảng khác | Mốc chỉ dùng máy ảo Android debug và widget. Đo trên thiết bị thật khi đến 9.7, ghi giới hạn riêng từng nền tảng. | Vy kiểm tra hành trình, Hoàng hỗ trợ bản cài |

## 5. Cách chạy lại kiểm tra dự án

Dùng Flutter 3.35.7 với dependency đã có. Đổi mã thiết bị khi cần. Bộ thu ảnh độc lập được bàn giao kèm log riêng ngoài mã dự án.

```sh
git status -sb
git diff --check
git diff --cached --check
python scripts/validate_b0_fixtures.py
dart format --output=none --set-exit-if-changed lib test integration_test test_connected
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub integration_test/m2_demo_test.dart -d emulator-5554 --dart-define-from-file=config/demo.example.json --reporter expanded
flutter build apk --debug --no-pub --dart-define-from-file=config/demo.example.json
```

**Điểm dừng** · Đã ghi nhận mốc trước sửa. Việc tiếp theo nếu được giao là 9.1, giới hạn nút mô phỏng vào đúng môi trường và kiểm tra hàng đợi. Chưa duyệt các thay đổi hành vi hoặc hạ tầng của những gói sau.
