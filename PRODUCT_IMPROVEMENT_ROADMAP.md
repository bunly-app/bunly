# Bunly · Lộ trình hoàn thiện sản phẩm

**Bản đề xuất 1.0 · Mốc rà soát `feat/ui-ux-update@af18e98` · Giai đoạn 9–14**

**Quyết định đề xuất:** Bắt đầu bằng việc bảo vệ ghi chú và kiểm soát yêu cầu AI. Đồng thời, nhóm nội dung có thể duyệt dữ liệu N5/N4. Chỉ mở rộng tính năng sau khi người học có thể đi hết hành trình chính và giữ được kết quả khi mất mạng.

[Đặc tả Giai đoạn 9](PHASE_9_SPEC.md) · [PRD tổng thể](documents/planning/PRD-BUNLY-Full-Function-Baseline.md) · [PRD M3](documents/planning/PRD-M3-AI-Offline-Testing.md) · [Kế hoạch UI 0–8](IMPLEMENTATION_PLAN.md) · [Đặc tả Minimal Learning](UI_UX_CHANGE_SPEC.md)

## 1. Điểm xuất phát

Người học chính là người Việt học tiếng Nhật N5/N4. Chu trình cần bảo đảm gồm **gặp câu → xác nhận văn bản → hiểu mẫu → lưu → luyện → ôn → xem tiến độ**.

| Bằng chứng ở mốc bàn giao | Ý nghĩa khi lập kế hoạch |
|---|---|
| Giai đoạn 8 ghi nhận 100/100 Flutter test, 1/1 Android demo sau hai bản sửa bộ tìm và 2/2 hành trình demo. Đo trợ năng đạt 88/90, cả hai lần chưa đạt ở A05. | Giữ các bài kiểm thử cũ. Đo lại vùng nhấn email ở hai giao diện sáng và tối. Các số này thuộc lượt bàn giao trước, chưa phải kết quả Giai đoạn 9. |
| [Kho mẫu](assets/data/grammar.json) có 45 mẫu N5, 45 mẫu N4 và 168 ví dụ. [Kho luyện](assets/data/practice_questions.json) có 90 câu trắc nghiệm và 90 câu điền khuyết. | Mỗi mẫu có một câu mỗi dạng. [Hướng dẫn bàn giao](documents/development/TEAM-HANDOFF-GUIDE.md#L49) ghi nhận nội dung đang ở dạng nháp. Cần lưu quyết định duyệt từng ID. |
| [Báo cáo M3](documents/reports/Capstone-Report-3-AI-Testing.md) ghi nhận kết quả ở phiên bản trước. | Phải thử lại chế độ connected trên bản dự định phát hành. Kết quả demo, dữ liệu thử và độ khớp trên câu có sẵn không chứng minh chất lượng AI trên câu mới. |

**Phạm vi.** B1 gồm các yêu cầu B-FR-01–13 của PRD tổng thể. E1 là phần mở rộng có thể chọn sau. Các số giai đoạn bên dưới tổ chức công việc, không thay đổi mốc báo cáo môn học. Tài liệu này chưa cấp quyền thay đổi mã nguồn, dữ liệu, dependency, cấu hình, dịch vụ hoặc phát hành.

## 2. Thứ tự và điều kiện chuyển giai đoạn

| Giai đoạn | Kết quả người học nhận được | Phụ thuộc và quyết định |
|---|---|---|
| **9 · Ổn định** | Dữ liệu cá nhân được bảo vệ, thông báo đồng bộ đúng, thao tác AI rõ ràng, có đường phục hồi khi lỗi. | P0. Thực hiện theo [đặc tả chi tiết](PHASE_9_SPEC.md). Tách riêng các thay đổi hành vi và tích hợp. |
| **10 · Nội dung** | Học từ ví dụ, đáp án, lời giải đã được duyệt. | P0. Có thể duyệt song song GĐ9. Chốt ID và phiên bản trước khi nhập vào kho dùng chung. |
| **11 · Kế hoạch học** | Mở Hôm nay biết nên học gì, ôn gì và nhận nhắc đúng giờ đã chọn. | P1. Dùng dữ liệu đã duyệt và lịch ôn đáng tin cậy. Nhắc học là yêu cầu B1. |
| **12 · Luyện và theo dõi** | Tìm được lỗi cần sửa, nhìn thấy tiến bộ thật và luyện lại từ Sổ học. | P1 cho thống kê B1. P2 cho flashcard và các tiện ích mở rộng. |
| **13 · Dịch, nói và AI mở rộng** | Hiểu lỗi trong câu tự tạo, có thể sửa và thử lại. | P2, E1. Chỉ thực hiện sau khi chốt quyền riêng tư, lưu lịch sử, hạn mức và thước đo chất lượng. |
| **14 · Nghiệm thu** | Có bản cài đặt được kiểm chứng với phạm vi hỗ trợ rõ ràng. | Bắt buộc trước khi phát hành. Có thể chuyển thẳng từ phần B1 của GĐ12 sang GĐ14 nếu hoãn E1. |

P0 liên quan tính đúng đắn, dữ liệu và độ tin cậy. P1 hoàn thiện việc học hằng ngày. P2 là đề xuất mở rộng. **Không dùng mức ưu tiên để bỏ qua yêu cầu B1.**

## 3. Danh mục triển khai

Các đường dẫn là điểm bắt đầu rà soát. Chốt danh sách file sửa của từng giai đoạn sau khi kiểm tra lại nhánh và nhận phạm vi triển khai.

| Mã và chức năng | File trọng tâm | Rủi ro chính | Tiêu chí nghiệm thu đề xuất |
|---|---|---|---|
| 9 · Auth, ghi chú, đồng bộ, AI, trợ năng · B-FR-01, 03–06, 08, 11–13 | [Danh sách file theo từng gói](PHASE_9_SPEC.md#files) | Mất hoặc lộ dữ liệu, gửi trùng, báo thành công sai | Đạt các ca bắt buộc trong [bảng nghiệm thu](PHASE_9_SPEC.md#exit). Ghi riêng ca bị chặn. |
| 10A · Nội dung · B-FR-02, 07 | [grammar.json](assets/data/grammar.json), [practice_questions.json](assets/data/practice_questions.json), [test kho](test/data/curriculum_and_sync_test.dart) | Lỗi ngôn ngữ, đổi ID làm đứt ghi chú và lịch sử | Duyệt 90/90 mẫu, 168/168 ví dụ và 180/180 câu theo ID. Không có liên kết mồ côi. Mỗi mẫu còn đủ hai dạng bài, đáp án hợp lệ, lời giải khớp đề. So sánh bản đóng gói và bản connected cùng phiên bản. |
| 10B · Đánh giá nhận dạng · M3-EV-01–03 | [Bộ nhận diện](lib/features/analysis/domain/on_device_grammar_detector.dart), [hậu xử lý OCR](lib/features/ocr/domain/japanese_ocr_post_processor.dart), [test](test/domain/on_device_ai_test.dart) | Dùng lại câu trong kho làm kết quả cao giả tạo | Duyệt 50 câu độc lập có nhãn ID và 15 ảnh có bản chép chuẩn. Báo cáo CER trước/sau OCR, precision, recall, F1 theo ID và độ trễ p50/p95, tách trên máy và Cloud. Chốt ngưỡng trước khi đánh giá. |
| 11A · Hôm nay và luyện theo nhu cầu · B-FR-07–09 | [TodayScreen](lib/features/learning/presentation/today_screen.dart), [practice_engine.dart](lib/features/practice/domain/practice_engine.dart), [test](test/domain/practice_engine_test.dart) | Lặp mãi nhóm câu đầu, gợi ý sai cấp hoặc đổi cách chấm | Ưu tiên đến hạn, sau đó lỗi chưa giải quyết và nội dung hợp cấp. Thử hồ sơ mới, N5/N4, ít/nhiều thời gian và kho nhỏ. Cùng đầu vào kiểm thử tái tạo được phiên. Không lặp câu trong phiên hoặc ghi thêm kết quả khi mở lại. |
| 11B · Nhắc học · B-FR-10, INF-16 | [ProfileScreen](lib/features/learning/presentation/profile_screen.dart), [cài đặt](lib/features/settings/domain/app_settings_repository.dart), [pubspec](pubspec.yaml), [AndroidManifest](android/app/src/main/AndroidManifest.xml) | Lịch trùng, nhắc sai giờ hoặc sai tài khoản | Duyệt plugin và cấu hình hệ điều hành trước. Kiểm thử máy thật khi từ chối quyền, sửa giờ, đổi múi giờ, offline, tắt nhắc và đăng xuất. Chạm thông báo mở Hôm nay một lần. |
| 12A · Tiến độ và Sổ học · B-FR-03, 04, 09 | [ProgressScreen](lib/features/learning/presentation/progress_screen.dart), [lịch sử](lib/features/practice/presentation/practice_history_screen.dart), [Sổ học](lib/features/learning/presentation/notebook_screen.dart) | Trộn tự đánh giá với bài chấm hoặc tính cả lần thử lại | Đối chiếu thống kê với bộ dữ liệu tính tay gồm đúng, sai, bỏ qua, luyện lại và không có dữ liệu. Mở đúng mẫu cần ôn. Chỉ hiện thời gian thực học khi đã có phép đo. |
| 12B · Flashcard, tìm ghi chú, biểu đồ 7/30 ngày | [LearningOverview](lib/features/learning/domain/learning_overview.dart), [Sổ học](lib/features/learning/presentation/notebook_screen.dart), [tiến độ](lib/features/learning/presentation/progress_screen.dart) | Tự đánh giá làm sai lịch ôn hoặc thống kê | Chốt cách ghi nhận trước khi xây dựng. Lật thẻ không tạo bài làm đúng. Tìm kiếm chỉ trả dữ liệu của người hiện tại. Biểu đồ dùng bản ghi thật. |
| 13 · Dịch, nói, lịch sử phân tích · E-FR-01–04 | [WritingPracticeScreen](lib/features/practice/presentation/writing_practice_screen.dart), [SpeechDraft](lib/features/ocr/domain/speech_draft.dart), [kết quả](lib/features/analysis/presentation/sentence_result_screen.dart) | Chấm sai câu mở, gửi nháp, lưu giọng nói ngoài ý muốn | Có thể sửa bản chép và xác nhận trước khi gửi. Thử nhiều đáp án đúng, từ chối micro và mất mạng. Tách nhận dạng, góp ý cấu trúc và điểm trắc nghiệm. Không mặc định lưu âm thanh hoặc nhận chấm phát âm. |
| 14 · Kiểm chứng bản phát hành | [Hướng dẫn chạy](documents/development/GETTING_STARTED.md), [kiểm thử Android](integration_test/m2_connected_test.dart), [báo cáo cuối](documents/reports/Capstone-Report-4-Final-Defense.md) | Dùng kết quả của SHA khác hoặc nhầm demo với bản thật | Lập bảng B-FR-01–13 và NFR theo đúng SHA, đối chiếu bản cài release, quyền A/B, mất mạng, trợ năng, hiệu năng và lỗi mở. Nêu rõ nền tảng chưa kiểm chứng. |

**Thứ tự duyệt nội dung.** Xử lý trước 12 câu trắc nghiệm lặp cùng nhóm đáp án gây nhiễu và [câu “nên đi khám”](assets/data/practice_questions.json#L1283) có ngữ cảnh tiếng Nhật về uống thuốc. Sau khi duyệt bộ hiện tại, có thể cân nhắc 3–5 ví dụ và 5–8 câu luyện mỗi mẫu. Đây là mục tiêu mở rộng chưa chốt.

## 4. Cách quản lý phạm vi và bàn giao

- Theo [phân công](documents/planning/BASELINE-DELIVERY-OWNERSHIP.md), đề xuất Vy phụ trách nội dung, trải nghiệm và kiểm thử người dùng, Hoàng phụ trách tích hợp và môi trường, Ánh rà kỹ thuật, đồng bộ và kiểm thử dữ liệu. Chưa ấn định ngày phát hành hoặc tự giao việc cho cá nhân.
- Duy trì Flutter 3.35.7, Material 3, Riverpod, Drift và Supabase theo [kiến trúc](documents/development/ARCHITECTURE.md). Tái sử dụng Minimal Learning và [Figma dự án](https://www.figma.com/design/39hHCJ2CmxZNbe5NAUd6sA/Bunly?node-id=0-1). Mọi thay đổi contract, dữ liệu, thư viện hoặc dịch vụ cần xác nhận phạm vi riêng.
- Đối chiếu [ma trận hạ tầng](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md), [PRD M2](documents/planning/PRD-M2-Architecture-Base.md) và [tài liệu môn học](CROSS_PLATFORM_CAPSTONE_KNOWLEDGE_PACK.md). Các bằng chứng M2/M3 giữ nguyên theo mốc lịch sử.
- Mỗi hạng mục ghi **chưa chạy / bị chặn / không đạt / đạt**, SHA, chế độ, thiết bị, dữ liệu thử, kết quả mong đợi và thực tế, người rà soát, liên kết bằng chứng đã che dữ liệu riêng tư. Chưa có bằng chứng thì chưa đánh dấu đạt.
- Hoãn N3–N1, thanh toán thật, mạng xã hội, bảng xếp hạng và viết lại nền tảng. Không sử dụng việc triển khai E1 để trì hoãn sửa lỗi dữ liệu hoặc quyền truy cập.
