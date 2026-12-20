# Bunly · Biên bản hồi quy 9.7 và bằng chứng bổ sung cho M2

**20/12/2026 · Nhánh `feat/product_improvement_stage9` · Bản ứng dụng [d8ff221](https://github.com/bunly-app/bunly/commit/d8ff2218a1ee77dc3094f7a415841b85e0e5facb)**

**Bàn giao để review nội bộ. Chưa đủ bằng chứng nghiệm thu toàn bộ Giai đoạn 9.** Còn thiếu Android connected, hai thiết bị thật, xác minh email, OCR và đối chiếu tiêu hao AI thật. Supabase Cloud chưa được triển khai trong đợt này.

[Tiêu chí 9.7](../../PHASE_9_SPEC.md#L130) · [Mốc 9.0](PHASE_9_0_BASELINE.md) · [Diff từ bản UI](https://github.com/bunly-app/bunly/compare/af18e98..d8ff221) · [Diff từ 9.3.3](https://github.com/bunly-app/bunly/compare/e4ad561..d8ff221)

## Phạm vi và mốc đối chiếu

| Gói | Commit và lần chạy CI | Thay đổi cần kiểm tra |
|---|---|---|
| 9.0–9.2 | [Mốc f609515](PHASE_9_0_BASELINE.md) · [0c4d119](https://github.com/bunly-app/bunly/actions/runs/50597037668) · [676bf43](https://github.com/bunly-app/bunly/actions/runs/50598117244) | Mô phỏng chỉ ở demo debug, khóa hai lựa chọn khi lưu, báo lỗi và cho thử lại. CI 676bf43 lỗi ở bước build APK. Các bản sau đã dựng lại thành công. |
| 9.3.1–9.3.3 | [f96b74b](https://github.com/bunly-app/bunly/actions/runs/50600574627) · [e4ad561](https://github.com/bunly-app/bunly/actions/runs/50602313399) | Phương án B, migration bổ sung và adapter RPC. Kiểm tra revision và danh tính thao tác. |
| 9.3.4 | [1978a5b](https://github.com/bunly-app/bunly/actions/runs/50603426428) | Lưu yêu cầu trước khi gửi, xử lý theo thứ tự từng bản ghi, giữ thao tác chưa rõ kết quả khi mở lại. |
| 9.3.5 | [c6feec1](https://github.com/bunly-app/bunly/actions/runs/50603761468) | Kiểm tra bản người dùng đã xem và hàng đợi trước khi giải quyết. Khi bản máy chủ đã xóa, chỉ lưu bản riêng với ID mới sau khi người dùng chọn. |
| 9.3.6 | [48f3c35](https://github.com/bunly-app/bunly/actions/runs/50603845340) | Kiểm chứng mất phản hồi, mở lại SQLite, sửa song song, xóa và cách ly tài khoản bằng SDK. |
| 9.4 | [93ae72d](https://github.com/bunly-app/bunly/actions/runs/50604238627) | Hai nút riêng cho AI và trên máy. Giữ nguyên nháp dài, kiểm tra quyền, hạn mức và tín hiệu mạng Android qua kênh có sẵn. |
| 9.5 | [fa727da](https://github.com/bunly-app/bunly/actions/runs/50604511639) | Phân biệt lịch trên thiết bị, mục chờ, lỗi và xung đột tại Hôm nay, Sổ học, Hồ sơ và banner. |
| 9.6 | [d8ff221](https://github.com/bunly-app/bunly/actions/runs/50622968340) | Vùng nhấn email, thử tải lại ghi chú, cuộn đến câu vừa chọn và kiểm tra Back. |
| 9.7 | Kiểm tra trên d8ff221 | Bổ sung biên bản. Không thay đổi mã nguồn ứng dụng. |

Từ `e4ad561` đến `d8ff221` có 21 file thay đổi gồm 13 file ứng dụng và 8 file kiểm thử. Không thay đổi thêm SQL, schema Drift, SDK, dependency, CI hay PRD trong đoạn này. Toàn bộ GĐ9 có migration [20261220080428](../../supabase/migrations/20261220080428_harden_personal_record_sync.sql) bổ sung đã được duyệt ở 9.3.2. Không dùng client mới với backend chưa áp hợp đồng RPC tương ứng.

## Kiểm tra tự động

Người thực hiện kiểm tra tự động là Codex. Các dòng sau sử dụng `d8ff221` trừ khi ghi mốc khác. Mã A1, A2, B và các mã ghi chú là bí danh dùng trong biên bản. Các lần chạy bổ sung bằng bộ đo tạm được tách khỏi tổng số test trong kho.

| Ca và môi trường | Thao tác và mong đợi | Thực tế và bằng chứng |
|---|---|---|
| Mã nguồn · Windows, Flutter 3.35.7, Dart 3.9.2 | Kiểm tra diff, fixture B0, định dạng, analyze | Đạt. `git diff --check e4ad561 HEAD` sạch ở bản ứng dụng. 105 file Dart, 0 thay đổi. Analyze không có lỗi. B0 đạt kiểm tra cấu trúc 12 mẫu, 24 câu, 10 ca phân tích, 4 ca đồng bộ và fixture lịch ôn, quota. |
| Unit và widget · Windows | `flutter test --no-pub --reporter expanded` | Đạt **142/142** so với 100 ở mốc 9.0. Cảnh báo Drift tạo nhiều AppDatabase vẫn xuất hiện. |
| Android demo · máy ảo medium_phone, API 36, 360 × 800 dp | [m2_demo_test.dart](../../integration_test/m2_demo_test.dart) với asset và SQLite. Lưu hồ sơ, lọc, lưu mẫu, cập nhật trạng thái, tạo và sửa ghi chú, Back | Đạt **1/1**. Dùng bộ nhập thử của Flutter. |
| APK demo · Windows | Dựng lại sau kiểm thử Android với `config/demo.example.json` | Đạt. SHA-256 `B76CFD6CAE484854B33D0F3981E2000CFB759FF1A8F9D278F9F3FCC55346D4C6`. Bản debug, chỉ dùng thử demo. |
| Flutter CI · Ubuntu | Kiểm tra lockfile, sinh lại Drift, đối chiếu file, format, analyze, test, dựng APK | Đạt. [Job Flutter](https://github.com/bunly-app/bunly/actions/runs/50622968340/job/156204539363). |
| Supabase local · Ubuntu trên GitHub Actions | Khởi động dịch vụ cô lập, lint, kiểm thử SQL, Auth và đồng bộ SDK | Đạt [job database](https://github.com/bunly-app/bunly/actions/runs/50622968340/job/156204539669). [Base checks](../../.github/workflows/checks.yml) dùng tài khoản test tạo sẵn, `TEST_SIGNUP_FIRST=false`. Không chạy nhánh Android `TEST_OFFLINE_CYCLE`. |

## Biên bản theo kịch bản

| Mã ca và môi trường | Đầu vào, thao tác và mong đợi | Kết quả, trạng thái và bằng chứng |
|---|---|---|
| 9.1–9.2 · widget | Mở Sổ học, thử mô phỏng demo debug và connected giả lập, chạm nhanh, chuyển tab, gây lỗi lưu rồi thử lại | Đạt trong [stitch_ui_test](../../test/presentation/stitch_ui_test.dart) và [personal_test](../../test/presentation/personal_test.dart). Chỉ demo debug cho mô phỏng. Hai nút cùng khóa khi đang xử lý. Chưa chạy release trên máy thật. |
| 9.3.4 · SQLite | Nhiều lần sửa và xóa cùng ID, đóng/mở DB, mất phản hồi, thao tác cũ không đủ thông tin | Đạt trong [learning_sync_test](../../test/data/learning_sync_test.dart) và [kiểm tra migration](../../test/data/practice_storage_and_migration_test.dart). Giữ thứ tự, dùng lại yêu cầu đã ghi nhận, giữ hàng chưa xác minh để đối soát. |
| 9.3.5–6 · Supabase local, A1/A2 | A1 và A2 cùng chủ, ghi chú N1 revision 1. A1 sửa trước, A2 sửa từ bản cũ. Chọn bản máy chủ rồi xóa ở A1 | Đạt. A2 nhận 1 xung đột, chọn bản revision 2. Sau xóa cả hai có 0 ghi chú N1 hiển thị, A2 nhận revision 3. [Test SDK](../../test_connected/m2_connected_test.dart). |
| 9.3.6 · Supabase local, A1 | N2 đã được máy chủ nhận nhưng 1 thao tác còn chờ ở SQLite. Đóng DB, mở lại, thử lại | Đạt. Giữ operation ID, hàng đợi 1 → 0, N2 vẫn chỉ có revision 1. |
| 9.3.6 · Supabase local, A1/A2/B | A2 sửa N2 khi A1 xóa. A2 chủ động lưu bản riêng. Tài khoản B thử truy cập dữ liệu A | Đạt. N2 vẫn bị đánh dấu xóa ở revision 2. A1 và A2 cùng thấy 1 ghi chú mới N3, cùng ID, mỗi hàng đợi còn 0. B thấy 0 bản sao, ghi trái quyền bị chặn. Hai phiên SDK dùng hai kho SQLite riêng. |
| 9.4 · widget và kho thử | Thử các độ dài 0, 1, 1.000, 1.001, 2.000, 2.001 sau chuẩn hóa, Unicode, hết lượt, chưa rõ quota, chạm kép và timeout | Đạt [kiểm tra client](../../test/presentation/ocr_ai_practice_flow_test.dart). Rỗng hoặc quá 2.000 khóa xử lý, giữ đủ nháp. 1.001–2.000 chỉ xử lý trên máy. Kiểm tra lại yêu cầu cũ dùng cùng ID. Chưa xác minh số lượt thực bị trừ. |
| 9.4B · Android 16 API 36, demo, bộ đo tạm trước khi chốt H05 | Đọc tín hiệu qua kênh native, bật rồi tắt chế độ máy bay trong máy ảo | Đạt 1/1. Đã quan sát có mạng → mất mạng → có mạng và các lần chuyển tiếp chưa biết. Có mạng được Android xác thực không bảo đảm API hoạt động. [Tham khảo Android Developers](https://developer.android.com/develop/connectivity/network-ops/reading-network-state). |
| 9.5 · widget | Lịch ôn demo có bài đến hạn, 0 chờ và 1 xung đột, lỗi đọc và lỗi gửi | Đạt trong phạm vi test. Ghi “Lịch ôn trên thiết bị” ở demo. Xung đột vẫn hiện khi 0 chờ. [Banner](../../test/data/curriculum_and_sync_test.dart) và [Sổ học, Hồ sơ](../../test/presentation/personal_test.dart). |
| 9.6a · A05 · widget 360 × 800 | Nhấn giữ email ngắn và dài ở sáng và tối, thử gần mép trên và kiểm tra Semantics | Đạt 4 tổ hợp. Vùng nhấn đạt ít nhất 48 × 48 dp, sao chép bằng clipboard giả lập. [Bài đo](../../test/presentation/auth_ux_and_settings_test.dart#L136). TalkBack chưa chạy. |
| 9.6b · H05 · widget | Lỗi đọc khi soạn mới và khi sửa. Nhấn “Thử tải lại” | Đạt 2/2. Chỉ đọc lại [notesProvider của mẫu đang mở](../../lib/features/grammar/presentation/grammar_detail_screen.dart#L523). Giữ nháp, ID sửa và số ghi chú 0 → 0 hoặc 1 → 1 khi tải lại. Không tự lưu. |
| 9.6c–d · I01 và I06 · widget | Chọn ví dụ khi bàn phím đóng/mở giả lập, thử kết quả trống từ hai tab | Đạt [sentence_flow_test](../../test/presentation/sentence_flow_test.dart). Thấy lại ô nhập, không tự phân tích. Back cho sửa, trở về route đầu giữ tab Hôm nay hoặc Tra cứu ban đầu. |
| 9.7 · D1 · Android demo, đo bổ sung | Tra cứu → lọc → tạo, sửa cùng ghi chú → Back → Sổ học | Đạt. D1 có 1 hàng trước và 1 sau sửa, ID giữ nguyên, Sổ học hiển thị nội dung đã sửa. |
| 9.7 · D2 · Android demo, cùng lượt với D1 | Hôm nay → nhập câu Nhật → phân tích cục bộ → lưu câu → luyện mẫu → nộp một, bỏ qua một → Tiến độ → lịch sử | Đạt. Ghi chú 1 → 2. Kết quả 0 → 2, đúng 1, bỏ qua 1, lịch sử hiển thị bỏ qua. Khi khởi tạo lại cây ứng dụng trong cùng tiến trình vẫn đọc được D1 và hai ID kết quả. Chưa thử buộc dừng tiến trình Android. |
| 9.7 · responsive, widget có fixture | 320 × 640, 360 × 800, 800 × 360, 1024 × 768, 1440 × 900 dp × chữ 1,0 / 1,4 / 2,0 × hệ thống sáng/tối. Dựng và cuộn màn xác minh email, xác nhận câu, chi tiết mẫu, Sổ học, Hồ sơ, Hôm nay | Đạt 30/30 tổ hợp, 180 lượt hiển thị, không ghi nhận exception của Flutter. Đây là kiểm tra bố cục tự động. Chưa kiểm duyệt trực quan mọi trạng thái hoặc xác minh desktop native. |

## Rủi ro và điều kiện còn mở

| Ưu tiên | Trạng thái và ảnh hưởng | Bước kiểm chứng tiếp theo |
|---|---|---|
| Cao · hàng đợi cũ | Chưa chạy trên dữ liệu cũ thực tế. Mục thiếu dấu phiên bản hàng đợi, kể cả mục chưa gửi do 9.3.3 tạo, hoặc ID không hợp lệ/trùng được giữ lại. Thao tác mới của cùng bản ghi có thể phải chờ. | Nhóm đồng bộ cần kiểm kê bản sao đã ẩn danh và đối chiếu trạng thái máy chủ trước khi quyết định chuyển đổi. Không tự xóa hàng, gửi lại với ID khác hay quay lui client khi chưa kiểm chứng khả năng đọc hàng đợi. |
| Cao · Android connected | Bị chặn. Máy kiểm thử không có Docker CLI sẵn dùng và không có phiên GitHub đăng nhập để chạy [workflow Android](../../.github/workflows/android-m2.yml) thủ công. | QA chạy trên backend cô lập có cấp quyền, kiểm tra đăng ký, xác minh, quên và đặt lại mật khẩu, liên kết hết hạn, khởi động nguội, đổi A/B và offline. Không tính bằng chứng M2 lịch sử cho bản này. |
| Cao · hai máy và AI | Bị chặn do thiếu hai điện thoại thật và dịch vụ AI được phép sử dụng. CI kiểm tra API từ chối xử lý khi AI chưa được bật. | QA kiểm tra mất mạng, OCR Nhật, sửa, lưu, đóng hẳn, mở lại, lên mạng, đối chiếu hai máy và quota trước/sau. Chưa nghiệm thu đầy đủ Q2, M3-FR-05/06. |
| Trung bình · thiết bị | Chưa chạy IME Nhật đang soạn, TalkBack, focus và xoay thật, quyền camera/micro, giọng nói và lỗi lưu ở thiết bị thật. | QA kiểm tra trên phần cứng, đối chiếu vùng nhấn và nội dung đọc, xác minh thao tác hủy và thử lại. |
| Trung bình · môi trường | Cảnh báo Drift và cảnh báo công cụ đọc XML SDK v3 gặp metadata v4 từng xuất hiện ở mốc 9.0. Không có lỗi build bản cuối. | Nhóm phát triển kiểm tra vòng đời database trong test và độ tương thích Android SDK riêng. |

Không thực hiện deploy, merge, reset dữ liệu hay đưa tài khoản và cấu hình riêng vào Git. Giai đoạn 10 chưa bắt đầu.
