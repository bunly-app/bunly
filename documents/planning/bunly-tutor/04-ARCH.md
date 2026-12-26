# 04 · Kiến trúc đề xuất

Giữ Flutter, Riverpod, Drift và lớp tích hợp Android hiện tại. Mọi suy luận trên dữ liệu người học chạy trên điện thoại. Khảo sát khả năng thật của máy trước khi chọn thư viện. Không đưa phụ thuộc Android vào domain hay nhánh build Web.

```text
Học / Sổ học / OCR đã xác nhận
             ↓ grammarId
Chi tiết → Lượt luyện → Đề khác ngữ cảnh → Tiến độ
               ↑               ↓
        Bản nháp chung    Kết quả một lần gửi
       ↗      ↑       ↖         ↓
   Viết      Gõ       Nói   Kho tiến độ cục bộ
```

## Phân công lớp và ranh giới

| Điểm nối | Thay đổi dự kiến | Quy tắc |
|---|---|---|
| [AppShell](../../../lib/app/app_shell.dart) | Ba tab, ba bộ điều khiển cuộn. Dùng đích theo tên khi chuyển sang tìm kiếm. | Giữ hồ sơ, cảnh báo đồng bộ, back và giảm chuyển động. |
| [Tra cứu](../../../lib/features/grammar/presentation/grammar_screen.dart), [Hôm nay](../../../lib/features/learning/presentation/today_screen.dart) | Một màn Học ghép đề xuất và catalog. Gọi use case chọn bài, không tự chấm trong widget. | Một danh sách cuộn chính. Giữ bộ lọc, nguồn catalog và trạng thái lỗi thật. |
| [Chi tiết](../../../lib/features/grammar/presentation/grammar_detail_screen.dart) | Tra theo grammarId và phiên bản. Vào gia sư khi gói đã duyệt, giữ lối vào bài tập cũ. | Bỏ liên kết cố định sang Phú Sĩ ở nơi không liên quan. |
| [Đối đáp](../../../lib/features/practice/presentation/dialogue_screen.dart) | Controller quản lý nháp, phiên mic, xác nhận và phản hồi. | Không thay cả field.text bằng kết quả trễ. |
| [Domain luyện tập](../../../lib/features/practice/domain/dialogue.dart) | Use case chọn tình huống, nhận câu đã xác nhận, đánh giá và lưu kết quả qua interface. | Pure Dart, kiểm thử độc lập. Tách cơ chế chấm câu tự do khỏi so đáp án có sẵn. |
| [Daily](../../../lib/features/practice/domain/daily_lesson.dart) | Kết quả tự lập là loại bằng chứng riêng. | Không đổi ý nghĩa lượt ôn cũ, không quy đổi lịch sử thành đã vận dụng. |
| [Providers](../../../lib/app/providers.dart) | Dùng interface cho nhận giọng, nét bút, chấm, dữ liệu bài và tiến độ. Adapter Android ở data/native. | Trả trạng thái không hỗ trợ rõ ràng. Không gọi dịch vụ online thay thế. |

## Hợp đồng giữa hai agent

| Khái niệm | Trường bắt buộc và bất biến |
|---|---|
| LessonRef | grammarId, contentVersion, sceneId, contextFamily, phase. Đề tự lập có contextFamily khác lượt hướng dẫn. |
| Draft | turnId, revision, text, selection, activeInput, pendingRequestId. Nét bút và âm thanh tạm để ngoài bản ghi lưu trữ. |
| Recognition | turnId, revision, requestId, candidates, status. Phân biệt thiếu model, thiếu quyền, hủy, không chắc và sẵn sàng. |
| Evaluation | meaning, targetUse, form, confidenceState, issueCode, span, hintVi, retryAction. Khi thiếu bằng chứng để chấm, trả unknown. |
| Attempt | submissionId, lessonRef, assisted, result, occurredAt, evaluatorVersion. Không kèm giọng, ảnh, nét viết, bản chép hay câu trả lời. |

**Trình tự xử lý.** Gõ và nhận dạng chỉ sửa Draft. Khi chèn kết quả, kiểm tra đúng lượt, đúng revision và đúng request. Thay phần đang chọn hoặc chèn tại con trỏ. Lưu vị trí theo đơn vị của Flutter, tránh cắt ký tự tổ hợp. Chuyển khỏi mic hoặc ra nền thì hủy nghe, vô hiệu hóa callback muộn. Giữ nét đang viết khi đổi cách nhập trong lượt. Xóa dữ liệu tạm khi bỏ lượt, hoàn tất, đăng xuất hoặc đổi tài khoản.

**Khi bấm Trả lời.** Chốt một snapshot, chống gửi lặp bằng submissionId. Xác định ý định, kiểm tra mẫu, luật và bộ phân loại. Nếu xung đột hoặc ngoài phạm vi, gửi phản hồi chưa chắc. Chỉ lưu đã vận dụng khi đúng ý, đúng mẫu, không có lỗi mục tiêu chặn, không nhận gợi ý đáp án và đề thuộc ngữ cảnh mới. Lưu kết quả và trạng thái bài một lần. Nếu ghi thất bại, cho lưu lại cùng ID. Không hiện thành công giả.

**Lưu và đồng bộ.** Khảo sát lược đồ hiện có trước khi thêm bảng. Ưu tiên lưu mốc bài theo tài khoản, phiên bản và mã cảnh trên máy. Sau khi mở lại có thể quay đúng đề nhưng không khôi phục giọng hay bản nháp riêng. Không ghi sự kiện mới vào hàng đợi đồng bộ nếu chưa có hợp đồng cho phép. Giữ riêng demo/connected. Không dùng ID tài khoản thực trong log. Khi đổi tài khoản, kiểm tra cô lập. Thay đổi Drift cần migration và test nâng cấp. Không đổi schema hosted.

**Kiểm kê đường dữ liệu.** Rà cả mic tìm kiếm, mic đối đáp, OCR, đọc câu, công cụ phân tích, analytics, crash logs và ghi chú. Chặn đường gửi nội dung qua backend, kể cả khi người học đăng nhập. Chỉ đồng bộ dữ liệu nền đã được cho phép. Trên Web duy trì gõ và tra cứu với dữ liệu được phép, ẩn công cụ thiếu năng lực. Chưa cho phép gửi bài thật sang máy khác để suy luận.
