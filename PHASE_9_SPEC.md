# Giai đoạn 9 · Ổn định Bunly trước nghiệm thu

[← Lộ trình sản phẩm](PRODUCT_IMPROVEMENT_ROADMAP.md) · [Kế hoạch GĐ0–8, mục 4–6](IMPLEMENTATION_PLAN.md#L134) · [Đặc tả UI](UI_UX_CHANGE_SPEC.md) · [PRD M3](documents/planning/PRD-M3-AI-Offline-Testing.md#L87)

**Trạng thái dự thảo để duyệt · Mốc `af18e98` · Chưa triển khai hoặc nghiệm thu GĐ9.** Số dòng trỏ vào mốc này. Khi triển khai, đối chiếu lại tên lớp và diff hiện tại.

## 1. Mục tiêu và phạm vi quyết định

Người học có thể lưu ghi chú khi ngoại tuyến, xử lý bất đồng mà không ghi đè ngoài ý muốn, biết câu được xử lý ở đâu và tiếp tục học khi AI không khả dụng. Nhóm phải phân biệt kết quả quan sát bằng máy, bằng test cô lập và bằng dịch vụ thật.

| Mức độ | Căn cứ hiện có | Ảnh hưởng và ưu tiên |
|---|---|---|
| High | `NotebookNote` cho mô phỏng theo kiểu repository. Cả hai chế độ dùng cùng lớp. `simulateNoteConflict` xóa các thao tác đang chờ của ghi chú rồi tạo xung đột giả lập. | Nguy cơ thay đổi dữ liệu chờ gửi. Chưa ghi nhận mất dữ liệu thật. Làm 9.1 trước mọi UAT có ghi dữ liệu. |
| High | Hai lựa chọn giải quyết xung đột chưa có khóa và lỗi riêng. Worker còn dùng `upsert` sau khi đọc trước. | Người dùng có thể chọn hai lần hoặc ghi trên phiên bản cũ. Tách phần phản hồi UI 9.2 khỏi bảo đảm ghi 9.3. |
| High | Phép thử GĐ8 với quota bằng 0 vẫn tới repository thử khi chạm AI với văn bản hợp lệ. | Có thể tạo yêu cầu không cần thiết. Chưa có bằng chứng trừ lượt sai trên máy chủ. Ưu tiên 9.4. |
| Medium | Ở A05, vùng nhấn giữ email đo được 238 × 40 dp, sáng và tối. Ví dụ I01 không đưa người dùng về ô nhập. H05 thiếu tải lại. | Khó sao chép email, kiểm tra câu hoặc phục hồi sau lỗi. Xử lý trong 9.5–9.6. |
| Medium | Khi có lịch đến hạn, `isTentative == false` có thể xuất hiện ở demo. Màn Hôm nay có thể báo máy chủ đã xác nhận. | Hiểu nhầm dữ liệu đã lên máy chủ. Đây là nhận định từ mã cần tái hiện trong 9.5. |

**Phạm vi phê duyệt.** Đây là kế hoạch cho công việc mới. X1, X2, X3 và X5 từng được tách khỏi các giai đoạn UI. Chưa tự động mở lại các thay đổi state, callback, routing, repository hay API. Mỗi gói cần được giao trước khi sửa. Riêng 9.3 và nguồn trạng thái mạng của 9.4 phải được duyệt về kỹ thuật trước khi viết mã. Nếu thiếu quyền hoặc tín hiệu thì ghi bị chặn và tiếp tục các gói độc lập.

Giữ nguyên dữ liệu và schema, ID, cơ chế đăng nhập, cách tính điểm, thuật toán SRS, định mức AI, hợp đồng công khai của widget và thiết kế Minimal Learning. Không thay PRD, nâng SDK, cài thư viện, tạo migration, tự triển khai hosted hay đưa cấu hình cục bộ vào Git. Nếu một tiêu chí đòi thay đổi ngoài giới hạn này, ghi phương án và xin quyết định riêng. X4 chỉ chạy hồi quy. Hai lỗi bộ tìm X6 đã được sửa trước GĐ9.

<a id="files"></a>
## 2. File dự kiến và thứ tự làm việc

**Cột sửa** là giới hạn đề xuất khi gói được duyệt. **Cột kiểm thử** nêu file hiện có để bổ sung ca còn thiếu hoặc chạy lại. File chỉ để đọc được nêu trong từng mục. Không mặc định sửa mọi file trong bảng.

| Gói | File dự kiến sửa | Kiểm thử liên quan | Điều kiện bắt đầu |
|---|---|---|---|
| 9.0 · Chụp mốc | Không sửa | [demo Android](integration_test/m2_demo_test.dart), bộ test hiện hành | Kiểm tra Git, SDK và thiết bị |
| 9.1 · Cô lập mô phỏng | [notebook_screen.dart](lib/features/learning/presentation/notebook_screen.dart#L587) | [stitch_ui_test.dart](test/presentation/stitch_ui_test.dart), [learning_sync_test.dart](test/data/learning_sync_test.dart#L244) | Duyệt X5 về hiển thị nút |
| 9.2 · Chọn bản ghi chú | [notebook_screen.dart](lib/features/learning/presentation/notebook_screen.dart#L603), [sync_banner.dart](lib/features/learning/presentation/sync_banner.dart#L113) nếu cần phản hồi lỗi đồng bộ | [personal_test.dart](test/presentation/personal_test.dart), [learning_sync_test.dart](test/data/learning_sync_test.dart) | Sau 9.1, duyệt trạng thái bận và lỗi X5 |
| 9.3 · Phiên bản và hàng đợi | [learning_sync.dart](lib/features/learning/data/learning_sync.dart#L139), [local_learning_repository.dart](lib/features/learning/data/local_learning_repository.dart#L202). [providers.dart](lib/app/providers.dart) chỉ khi phải đổi cách nối adapter | [learning_sync_test.dart](test/data/learning_sync_test.dart), [repositories_test.dart](test/data/repositories_test.dart), [connected](test_connected/m2_connected_test.dart#L189) | Duyệt chuyển đường ghi sang RPC và xử lý bản ghi cũ. Có thể rà contract song song 9.2 |
| 9.4 · Xác nhận câu và AI | [sentence_review_screen.dart](lib/features/analysis/presentation/sentence_review_screen.dart#L294) | [ocr_ai_practice_flow_test.dart](test/presentation/ocr_ai_practice_flow_test.dart#L109), [sentence_flow_test.dart](test/presentation/sentence_flow_test.dart), [ocr_and_analysis_test.dart](test/domain/ocr_and_analysis_test.dart), [sentence_preview_test.dart](test/domain/sentence_preview_test.dart) | Duyệt X1. Phần không phụ thuộc mạng có thể làm sau 9.0 |
| 9.5 · Trạng thái lưu và lịch ôn | [today_screen.dart](lib/features/learning/presentation/today_screen.dart#L99), [profile_screen.dart](lib/features/learning/presentation/profile_screen.dart#L411), [sync_banner.dart](lib/features/learning/presentation/sync_banner.dart#L113), [notebook_screen.dart](lib/features/learning/presentation/notebook_screen.dart#L96) theo các sai lệch đã xác minh | [app_shell_test.dart](test/presentation/app_shell_test.dart), [personal_test.dart](test/presentation/personal_test.dart), [stitch_ui_test.dart](test/presentation/stitch_ui_test.dart) | Dùng lại tín hiệu có sẵn. Phối hợp 9.2 để tránh sửa chồng |
| 9.6 · Phục hồi thao tác và trợ năng | [email_verification_screen.dart](lib/features/auth/presentation/email_verification_screen.dart#L102), [grammar_detail_screen.dart](lib/features/grammar/presentation/grammar_detail_screen.dart#L510), [sentence_review_screen.dart](lib/features/analysis/presentation/sentence_review_screen.dart#L755) | [auth_ux_and_settings_test.dart](test/presentation/auth_ux_and_settings_test.dart), [personal_test.dart](test/presentation/personal_test.dart), [sentence_flow_test.dart](test/presentation/sentence_flow_test.dart) | A05 có thể làm độc lập. H05 và I01 cần duyệt X2, X3 |
| 9.7 · Nghiệm thu | Không mặc định sửa mã. Lập biên bản theo mục 5 | [demo](integration_test/m2_demo_test.dart), [Android connected](integration_test/m2_connected_test.dart), [Auth/API](test_connected/m2_connected_test.dart) | Có thiết bị và tài khoản thử được phép sử dụng |

## 3. Đặc tả và tiêu chí từng gói

### 9.0 · Chụp mốc

- Kiểm tra nhánh, SHA, file staged, chưa theo dõi và thay đổi có sẵn. Đối chiếu [SDK](.flutter-version), [hướng dẫn phát triển](documents/development/GETTING_STARTED.md) và [ma trận hạ tầng](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md).
- Ghi kết quả trước sửa, cảnh báo Drift và ca chưa chạy. Chụp A05 sáng/tối, Hôm nay có lịch đến hạn, Sổ học với ghi chú thử và màn xác nhận câu ở quota 0. Dùng fixture cô lập để tạo trạng thái khó tái hiện. Không kích hoạt mô phỏng trên dữ liệu connected.
- **Đạt khi** có mốc so sánh tái lập được cho từng gói. Mỗi thiếu hụt phải có lý do và người phụ trách kiểm chứng.

### 9.1 · Ngăn tạo xung đột giả lập trên tài khoản thật · X5

[AppConfig.connected](lib/app/config.dart) phân biệt chế độ. [learningRepositoryProvider](lib/app/providers.dart#L235) khởi tạo cùng một lớp cho cả hai chế độ. [Hàm mô phỏng](lib/features/learning/data/local_learning_repository.dart#L313) thao tác trực tiếp trên hàng đợi.

**Đề xuất** chỉ hiển thị và cho thực thi nút mô phỏng ở bản debug chạy demo với ghi chú chưa xung đột. Giữ khả năng gọi trong test cô lập. Không dựa riêng vào kiểu repository hay mất kết nối mạng. Không xóa xung đột đã tồn tại, không xóa hàm mô phỏng khỏi bộ test.

| Ca | Điều kiện và thao tác | Kết quả phải quan sát |
|---|---|---|
| 9.1a | Demo debug, ghi chú thử, chạm mô phỏng một lần | Có hai bản ghi chú phân biệt rõ. Không gọi dịch vụ từ xa. Nút mô phỏng biến mất ở ghi chú đã xung đột. |
| 9.1b | Connected debug và release, kể cả offline. Demo profile/release | Không thấy hoặc kích hoạt được điều khiển qua giao diện và cây trợ năng. Tải màn, chuyển tab và quay lại không tạo dữ liệu mô phỏng. |
| 9.1c | Ghi chú có thao tác chờ gửi, dùng kho thử cô lập | So sánh số hàng, ID thao tác và nội dung trước/sau khi mở Sổ học. Không có thao tác bị thay bằng xung đột giả. |

### 9.2 · Giải quyết xung đột một lần · L02, X5

Giữ hai lựa chọn và ý nghĩa của `keepLocal`. Tại `_ConflictResolutionCard`, quản lý bận theo ID ghi chú, tránh dùng thứ tự thẻ. Chặn vào lại ngay lúc nhận thao tác, khóa cả hai nút của cùng ghi chú và thông báo tiến trình cho trình đọc màn hình. Không tự chọn khi dựng lại widget.

- **9.2a · Đang ghi.** Trên kho thử có độ trễ, chạm nhanh cùng nút và hai nút đối nhau. Chỉ có một lần gọi `resolveNoteConflict` với lựa chọn đầu. Chuyển tab rồi về không phát sinh lần gọi khác. Ghi chú khác không bị chọn theo.
- **9.2b · Ghi cục bộ thất bại.** Giữ cả hai bản và nội dung đang đọc, báo “Chưa lưu được lựa chọn. Hãy thử lại.” Mở lại hai nút khi an toàn. Không báo thành công hoặc tự ghi lại. Thử lại thủ công chỉ tạo một lần xử lý mới.
- **9.2c · Ghi cục bộ thành công.** Giữ bản máy thì giữ nguyên nội dung người học và tạo đúng một thao tác chờ gửi nếu connected. Chọn bản máy chủ thì áp dụng đúng bản đã xem. Nếu gửi sau đó lỗi, báo trạng thái chờ hoặc lỗi đồng bộ và thử gửi lại thao tác cũ. Không gọi lại hàm giải quyết xung đột để thử gửi.
- **9.2d · Vòng đời.** Đóng màn, đổi tài khoản hoặc nhận bản mới trong lúc ghi không làm cập nhật thẻ sai, hiển thị dữ liệu chéo hay gọi cập nhật widget sau khi hủy. Dữ liệu đầu vào đã thay đổi thì yêu cầu người học xem lại.

### 9.3 · Bảo vệ bản ghi khi có hai thiết bị · B-FR-12, M3-FR-05

**Sai lệch cần duyệt.** [PRD M3](documents/planning/PRD-M3-AI-Offline-Testing.md#L87) yêu cầu RPC có kiểm tra phiên bản. [Luồng hiện tại](lib/features/learning/data/learning_sync.dart#L151) so sánh trước rồi gọi `remote.upsert`. Thiết bị khác có thể ghi trong khoảng giữa hai bước. [Khi xử lý xung đột](lib/features/learning/data/local_learning_repository.dart#L258) có chỗ đặt revision bằng 1. Đây là rủi ro từ source, chưa phải bằng chứng đã xảy ra mất dữ liệu.

**Phương án đề nghị nhóm kỹ thuật duyệt.** Đối chiếu [RPC đã khai báo](supabase/migrations/20261109213000_baseline_practice_review_sync.sql#L331) và [test SQL](supabase/tests/database/practice_review_sync.test.sql#L254) với môi trường thử được phép. Không sửa migration cũ. Xác minh cách ánh xạ ID, dữ liệu cũ, hàng đợi nhiều thao tác và các caller dùng chung trước khi thay adapter. Nếu contract hiện có không đủ, dừng và tách đề xuất riêng.

| Ca | Kết quả bắt buộc trước khi xác nhận đồng bộ |
|---|---|
| 9.3a · Thành công hoặc lặp | Một thao tác dùng một `operation_id` với cùng nội dung và phiên bản gốc. Với `applied` hoặc `duplicate_ack`, lưu revision do server trả về và xác nhận đúng hàng đã gửi. Không xóa thao tác mới hơn của cùng ghi chú. |
| 9.3b · Hai thiết bị cùng tài khoản | Hai máy sửa từ cùng phiên bản. Máy ghi sau nhận `conflict`, giữ bản cục bộ và `server_record` cùng `current_revision`. Lựa chọn rõ ràng của người học tạo quyết định mới. Nếu server lại thay đổi thì hiện lại xung đột. |
| 9.3c · Đứt mạng và khởi động lại | Thử mất mạng trước gửi và sau khi server đã ghi nhưng chưa nhận phản hồi. Khởi động lại còn hàng đợi. Gửi lại đúng ID không tạo bản ghi hay tác động lịch ôn lần hai. |
| 9.3d · Sửa và xóa | Thử một máy sửa, máy còn lại xóa. Bảo toàn dấu xóa `deleted_at`, không tự phục hồi ghi chú hoặc âm thầm bỏ bản sửa chưa giải quyết. Duyệt quy tắc nếu chưa rõ lựa chọn của người học. |
| 9.3e · Cách ly A/B | Tài khoản B không đọc, sửa hoặc đồng bộ tiếp hàng của A. Cùng bản build phải kiểm tra hồ sơ, mẫu lưu và trạng thái học theo revision máy chủ. Giữ đường ghi bài làm theo ID riêng. |

Nếu 9.3 chưa được duyệt, có thể nghiệm thu riêng hành vi giao diện 9.2. **Không đánh dấu M3-FR-05 hoặc hỗ trợ đồng bộ đa thiết bị là đạt.**

### 9.4 · Phân tích câu, OCR, hạn mức và mất mạng · I02–I05, Q1, Q2, X1

**9.4A · Có thể lập trình từ tín hiệu hiện có sau khi duyệt X1.** Dùng lại `_QuotaBanner`, `_OcrDiagnosticsBar`, `_SpeechDiagnosticsBar`, [AnalysisRequestSession](lib/features/analysis/domain/grammar_analysis.dart#L303) và [PreviewSentence](lib/features/analysis/domain/sentence_preview.dart#L24). Giữ key `sentence-primary-cta`, `sentence-offline-ai-cta`, `sentence-input`. Không hoán đổi đích của hai nút khi đổi thứ tự hiển thị.

**9.4B · Cần quyết định riêng về mạng.** `AppConfig.connected` chỉ cho biết chế độ chạy. Chưa xác định được nguồn theo dõi kết nối độc lập ở màn này. Chốt nguồn, độ tin cậy, thời điểm làm mới và cách kiểm thử trước khi thêm provider, adapter hoặc thư viện. Nếu thiếu tín hiệu, dùng nhánh “chưa biết”, đánh dấu ca offline bị chặn. Không suy ra offline chỉ từ timeout, lỗi quota hoặc việc thiết bị đang dùng Wi-Fi.

Áp dụng khóa bận và điều kiện văn bản cho từng hành động trước khi xét thứ tự ưu tiên. Các ca quota và mạng dưới đây giả định câu hợp lệ.

| Ca | Trạng thái | Kết quả nghiệm thu |
|---|---|---|
| 9.4a | Demo hoặc không có use case AI | Chỉ có hướng xử lý trên thiết bị. Chọn gợi ý không gọi repository AI, không tiêu lượt. |
| 9.4b | Rỗng sau chuẩn hóa, đang quét, nghe hoặc gửi | Rỗng khóa cả hai hành động phân tích. Bận chặn thao tác trùng. Không chặn nhập tay sau khi hủy quyền. |
| 9.4c | Connected, có quyền và còn lượt | AI là hành động chính khi đủ điều kiện. Cục bộ có nút riêng. Chỉ gọi sau thao tác rõ ràng. Thử chạm nhanh hai lần, chỉ sinh một yêu cầu logic. |
| 9.4d | Đã xác nhận hết lượt hoặc không có quyền | Ưu tiên trên máy. Không gửi yêu cầu AI mới. Phân biệt “Đã hết lượt AI” với tài khoản chưa được cấp quyền. Không đoán thời điểm cấp lại. |
| 9.4e | Mất mạng đã xác định rồi có mạng lại | Ưu tiên trên máy, khóa gửi mới, nêu “Cần kết nối mạng”. Khi mạng trở lại không tự gửi. Cho người học chủ động kiểm tra lại yêu cầu cũ khi có thể. |
| 9.4f | Hạn mức đang tải, chưa biết, lỗi hoặc timeout | Không coi chưa biết là 0. Giữ điều kiện quyền hiện hành và nút cục bộ. Làm mới quota không gửi câu. Nếu đã biết một lý do chặn khác thì lý do đó vẫn có hiệu lực. |
| 9.4g | Máy chủ trả đang xử lý, hoặc mất phản hồi | Giữ lần thử lại có giới hạn đang có trong [phương thức gửi](lib/features/analysis/presentation/sentence_review_screen.dart#L175). Với cùng yêu cầu, mọi lần kiểm tra dùng đúng ID và văn bản đã xác nhận. Giữ “Kiểm tra lại kết quả AI” cho trạng thái đang xử lý dù không còn lượt mới. Không tự tạo ID mới khi timeout. |
| 9.4h | Chỉnh nội dung sau yêu cầu trước | Nếu nội dung chuẩn hóa thay đổi, đánh giá lại điều kiện gửi mới. Không gắn kết quả cũ vào câu khác. Không gửi lại do xoay màn, chọn ví dụ hoặc tải lại hạn mức. |

**Kiểm chứng biên và tính riêng tư**

- Với chuỗi Nhật đơn giản sau chuẩn hóa, thử 0, 1, 1.000, 1.001, 2.000 và 2.001 ký tự. AI tối đa 1.000 code point, trên máy tối đa 2.000. Từ 1.001 đến 2.000 chỉ cho xử lý cục bộ. Giữ kiểm tra UTF-8, Unicode và [validator AI](lib/features/analysis/domain/grammar_analysis.dart#L181).
- Ô nhập hiện dùng `maxLength: 2000`. Thử dán 2.001 ký tự, kiểm tra cả nội dung thực còn trong ô và phản hồi cho người dùng. Không tự gửi bản bị cắt. Thử thêm CRLF, khoảng trắng, emoji, ký tự ghép, IME Nhật đang soạn. Nếu cần đổi cơ chế giới hạn nhập để đáp ứng I02, trình riêng trước khi thay.
- Chụp/chọn ảnh, hủy, ảnh không chữ, nhận dạng độ tin cậy thấp hoặc thiếu, từ chối quyền và sửa bản chép. Người học vẫn nhập tay được. Không tự gửi ảnh, âm thanh hoặc nháp. Kiểm tra văn bản đã xác nhận, ID, số lần gọi và số lượt ghi nhận ở backend thử. Test dùng kho giả chỉ chứng minh hành vi client.
- Kết quả cục bộ giữ nhãn “Độ khớp trên máy”, số do nguồn cung cấp và giải thích Q1. Không gán điểm khi thiếu dữ liệu. Kiểm tra đoạn tô đúng vị trí UTF-16 có emoji phía trước trong [SentenceResultScreen](lib/features/analysis/presentation/sentence_result_screen.dart). Đánh giá chất lượng trên tập độc lập ở GĐ10.

### 9.5 · Thông tin lưu và lịch ôn trung thực · S4, S6, L07

Đối chiếu [pendingSyncProvider](lib/app/providers.dart#L415) và [noteConflictsProvider](lib/app/providers.dart#L255). Số chờ đã loại xung đột. [Kho bài tập](lib/features/practice/data/local_practice_storage_repository.dart#L186) có thể ghi lịch demo với `isTentative` bằng false.

| Ca | Tiêu chí nghiệm thu |
|---|---|
| 9.5a · Demo | Có bài đến hạn vẫn chỉ ghi “Lịch ôn trên thiết bị”. Lưu thành công ghi “Đã lưu trên thiết bị”. Không có nhãn máy chủ xác nhận. Tính ngày đến hạn và thứ tự bài không đổi. |
| 9.5b · Connected | Thử có mục chờ, đang chạy, được xác nhận, lỗi gửi và xung đột. Hiển thị đúng từng trạng thái trong phạm vi dữ liệu đã biết. Chỉ dùng “Chờ mạng” khi thực sự biết mất mạng. Phân biệt lỗi đọc hàng đợi với lỗi gửi. |
| 9.5c · 0 chờ, 1 xung đột | Sổ học và banner giữ cảnh báo, kể cả sau chuyển tab. Hồ sơ không báo hoàn tất. Đề xuất dùng lại nguồn đếm xung đột sau khi duyệt X5. Nếu thiếu tín hiệu, ghi rõ giới hạn. |
| 9.5d · 0 chờ, không lỗi | Chỉ ẩn banner hoặc ghi “Không có mục chờ” khi chỉ biết số đếm. Muốn hiện “Đã đồng bộ” phải có xác nhận thành công đúng phạm vi, không có lỗi hoặc xung đột liên quan. Nếu thiếu bằng chứng thì chưa đạt đầy đủ M3-FR-06. |

### 9.6 · Khả năng phục hồi và trợ năng · A05, H05, I01, I06

| Ca | Thao tác | Tiêu chí nghiệm thu |
|---|---|---|
| 9.6a · A05 | Nhấn giữ email ngắn/dài ở sáng và tối, kiểm tra bằng Semantics và TalkBack | Vùng thực nhận nhấn giữ ít nhất 48 × 48 dp. Sao chép được, không chồng nút, không đọc lặp. Đo lại hai ca 238 × 40 dp. Đệm ngoài đơn thuần không đủ. |
| 9.6b · H05, X2 | Gây lỗi đọc khi đang soạn hoặc sửa ghi chú. Chọn “Thử tải lại” sau khi được duyệt thêm callback | Chỉ làm mới `notesProvider(point.id)` của mẫu hiện tại. Giữ nháp và ID bản sửa, không gọi lưu, không sinh ghi chú mới. Lỗi ghi vẫn có thông báo riêng. |
| 9.6c · I01, X3 | Cuộn xuống ví dụ cuối, chọn câu, thử bàn phím mở/đóng | Vùng nhập trở lại tầm nhìn. Không tự yêu cầu focus, mở bàn phím hay gọi phân tích. Nội dung và dấu chọn đúng câu. |
| 9.6d · I06 | Mở từ Hôm nay và Tra cứu, thử kết quả trống rồi quay lại | Đọc lại và sửa được câu. Ghi lại tab đích theo từng lối vào. Hiện `popUntil` về route đầu, không tự chuyển sang Tra cứu. Nếu cần đi thẳng tới tab, xin duyệt routing riêng. |

### 9.7 · Nghiệm thu trên thiết bị

Chạy riêng từng nhóm dưới đây. Phân biệt hai thiết bị dùng **cùng một tài khoản** để thử xung đột với hai tài khoản **A và B khác nhau** để thử cách ly dữ liệu. Tài khoản B không được cấp quyền truy cập ghi chú của A để dựng tình huống xung đột.

1. **Android demo.** Chạy bài tự động, sau đó thử hai hành trình GĐ8 từ Hôm nay qua phân tích, lưu, luyện, lịch sử và từ Tra cứu qua bộ lọc, ghi chú, Sổ học. Thử Back, khởi động lại, lỗi lưu và cả hai nhánh nộp/bỏ qua của X4.
2. **Connected trên môi trường thử.** Thử đăng ký, xác nhận email, đăng nhập, quên và đặt lại mật khẩu khi app mở và tắt hẳn, liên kết hết hạn, khôi phục phiên, đăng xuất, đổi A/B. Không thấy dữ liệu A trong phiên B. Tài khoản được tạo sẵn không thay thế kiểm tra mở thư thật.
3. **Offline sang online.** Trên Android thật, bật chế độ máy bay, OCR ảnh Nhật, sửa và xác nhận, đối chiếu cục bộ, lưu ghi chú, khởi động lại, bật mạng, kiểm tra đẩy dữ liệu và mở trên thiết bị thứ hai cùng tài khoản. Thử 9.3b–d với dữ liệu riêng. Thử AI trên môi trường được cấp phép, đối chiếu quota trước và sau.
4. **Responsive và trợ năng.** Thử 320 × 640, 360 × 800, 800 × 360, 1024 × 768 và 1440 × 900 dp trên màn bị ảnh hưởng. Ghi tổ hợp đã chạy với chữ 1,0, 1,4 và 2,0, sáng/tối/hệ thống, bàn phím Nhật, xoay, TalkBack và focus. Không tràn, mất nội dung, che nút hoặc đổi dữ liệu. Với A05 đo lại ở 360 × 800, cả hai theme và cùng cấu hình đo GĐ8. Chiều rộng mô phỏng không chứng minh hỗ trợ desktop native.
5. **Phân loại bằng chứng.** Ghi thiết bị, hệ điều hành và mode. Tách test fixture, SQLite demo, Supabase local, hosted thử và thiết bị thật. Che thông tin tài khoản, nội dung riêng, token và mã khôi phục. Không dùng dữ liệu người học thật để gây lỗi.

**Kết quả bắt buộc khi đối chiếu.** Với mỗi hành trình, ghi ID thử đã ẩn danh, số bản ghi và trạng thái trước/sau. Hai thiết bị phải hội tụ về cùng phiên bản sau khi giải quyết xong. Sửa ghi chú không sinh bản sao. Một lần nộp bài chỉ tạo một kết quả, bỏ qua không làm tăng số câu trả lời đúng. Không khẳng định đã kiểm tra liên kết email, xử lý giọng nói hay dịch vụ AI thật nếu chỉ chạy bài tự động bằng dữ liệu thử.

## 4. Lệnh kiểm tra dự kiến

Chạy các file test liên quan tại mục 2 sau từng gói. Trước bàn giao, dùng Flutter theo phiên bản đã ghim và kiểm tra toàn bộ. Thay `<device-id>` bằng thiết bị thử. Các lệnh dưới đây là hướng dẫn cho lượt triển khai.

```sh
git status -sb
git diff --check
git diff --cached --check
dart format --output=none --set-exit-if-changed lib test integration_test test_connected
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub integration_test/m2_demo_test.dart -d <device-id> --dart-define-from-file=config/demo.example.json
flutter build apk --debug --no-pub --dart-define-from-file=config/demo.example.json
```

Chỉ chạy hai lệnh tiếp theo khi có môi trường thử cô lập đã được phép và cấu hình tương ứng theo [hướng dẫn connected](documents/development/GETTING_STARTED.md#L100) và [bàn giao M2](documents/development/M2-TEST-HANDOFF.md). Xác minh thiết bị truy cập đúng backend thử. Kiểm tra cờ `TEST_OFFLINE_CYCLE` và `TEST_SIGNUP_FIRST`, ghi rõ nhánh nào đã thực sự chạy. Không commit cấu hình.

```sh
flutter test --no-pub test_connected/m2_connected_test.dart --dart-define-from-file=config/m2-test.local.json
flutter test --no-pub integration_test/m2_connected_test.dart -d <device-id> --dart-define-from-file=config/m2-test.local.json
```

Nếu sai hợp đồng, cần thay đổi SQL hoặc thiếu tài khoản, dừng gói phụ thuộc và báo phần chưa kiểm chứng. Không tự reset, triển khai migration hay cấp thêm hạn mức. Khi có thay đổi cơ sở dữ liệu được duyệt riêng, yêu cầu migration local, lint, test quyền A/B và kiểm tra tương thích trước khi tích hợp.

<a id="exit"></a>
## 5. Điều kiện bàn giao và xử lý khi không đạt

| Nhóm | Đủ bằng chứng khi | Nếu chưa đạt |
|---|---|---|
| Dữ liệu · 9.1–9.3 | Không tạo xung đột giả ngoài phạm vi. Cả hai lựa chọn, lỗi ghi, retry, hai máy cùng tài khoản và A/B đạt. Xác nhận không mất, lộ hoặc nhân đôi dữ liệu. | Chặn nghiệm thu đồng bộ. Giữ hàng đợi, dừng thử ghi nếu có dấu hiệu mất hoặc lộ dữ liệu. Không dùng xóa DB để che lỗi. |
| AI · 9.4 | Đạt các biên, hạn mức, mất mạng thật và cùng ID. Đối chiếu số lượt phía máy chủ. | Thiếu nguồn mạng hoặc quyền kiểm tra backend thì ghi Q2 chưa đạt đầy đủ. |
| UI · 9.5–9.6 | Thông báo đúng phạm vi, A05 đạt cả hai theme, thử lại giữ nháp và có bằng chứng cuộn, Back, trợ năng. | Ghi mã ca, kích thước, ảnh và bước tái hiện. Không hạ tiêu chí để đánh dấu đạt. |
| Hồi quy · 9.7 | Các test trước đây và test mới đạt, build và analyze đạt, không thêm lỗi runtime/console, không phát sinh thay đổi ngoài phạm vi. Có bằng chứng thiết bị thật và connected cho phần cam kết. | Có thể bàn giao phần đã đạt để review nội bộ. Không tuyên bố GĐ9 hoàn tất nếu ca bắt buộc bị chặn. |

**Mẫu biên bản** dùng một hàng cho mỗi ca và mỗi môi trường. Trạng thái gồm chưa chạy, bị chặn, không đạt và đạt.

| Mã ca | SHA, thiết bị, mode | Đầu vào và bước thử | Mong đợi | Thực tế, trạng thái | Bằng chứng đã che thông tin | Người kiểm tra, bước tiếp |
|---|---|---|---|---|---|---|
| 9.1b | Chưa chọn | Mở Sổ học với ghi chú thử trong connected | Không có nút mô phỏng | Chưa chạy | Chưa có | Chỉ định khi giao gói |

Tách các gói để có thể dừng hoặc hoàn tác riêng sau khi duyệt. Nếu thay đổi đường đồng bộ, phải chứng minh phiên bản cũ đọc được hàng đợi trước khi quay lui. Không tự khôi phục phiên bản cũ khi chưa xác minh tương thích. Báo cáo diff, file thay đổi, các tiêu chí đã và chưa đạt trước khi chuyển phần.
