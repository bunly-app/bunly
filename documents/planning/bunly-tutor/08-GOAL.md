# 08 · Lệnh giao việc cho hai agent

Dùng sau khi chủ sản phẩm duyệt phạm vi và yêu cầu triển khai. Hai khối sau độc lập. Gửi Codex trước để chốt giao kèo T00. Khi chỉ có một agent, đọc cả hai và chạy lần lượt theo [06](06-DELIVERY.md). Không bật automation chỉ từ tài liệu này.

## Codex

```text
Mục tiêu là Bunly Android trên Samsung A11, gia sư chuyên ngữ pháp hoạt động hoàn toàn trên điện thoại. Đọc AGENTS.md và documents/planning/bunly-tutor/README.md, sau đó đọc 01 đến 07. Kiểm tra HEAD, trạng thái, thay đổi có sẵn và ghi lại mốc xuất phát. Không xóa hoặc ghi đè công việc của người khác.

Bắt đầu T00. Công bố hợp đồng LessonRef, Draft, Recognition, Evaluation, Attempt và quyền sở hữu file cho Antigravity. Phụ trách T02, T03, T05, T06, T08, T09 và tổng hợp T10. Ưu tiên kiểm tra rủi ro Voice trên A11 và làm trọn bài 〜たい bằng gõ. Nếu thiếu model hay thiết bị, báo đúng phần bị chặn, đi tiếp phần độc lập. Không giả kết quả thu âm, AI, OCR hoặc Supabase.

Dùng Flutter theo pin, domain Dart thuần, use case và providers.dart. Không cho dữ liệu người học rời điện thoại. Không tự tải/cài, dùng cloud, cấp quyền, bật mic, xem ảnh riêng, sửa dịch vụ, commit, push hay phát hành. Chỉ thử A11 khi được giao, dùng một ứng dụng, cuối phiên tắt và kiểm tra màn hình. Kiểm tra hồi quy trước khi nhân rộng.

Sau mỗi mốc chạy lệnh phù hợp trong 07, đọc kết quả và điền bàn giao 06. Nếu có dữ liệu hạn mức Codex, ghi điểm dừng trước khi một cửa sổ còn 10% hoặc ít hơn. Không hứa tự chạy tiếp khi chưa có lịch và quyền. Khi tiếp tục hãy kiểm tra lại HEAD, thay đổi của agent khác, trạng thái test và task đầu tiên chưa đạt. Phân biệt đã kiểm chứng, lỗi, bị chặn và chưa chạy.
```

## Antigravity

```text
Đọc AGENTS.md và toàn bộ documents/planning/bunly-tutor, ưu tiên 01, 02, 03, 06 và 07. Kiểm tra thay đổi sẵn có và nhận hợp đồng T00 từ Codex. Chịu trách nhiệm T01, T04, T07 và phần UI của T10. Làm trong checkout hiện tại. Khi thiếu giao kèo, soạn nội dung và ca kiểm thử độc lập trước, không tự sửa interface dùng chung.

Thiết kế ba tab Học, Sổ học, Tiến độ. Tra cứu và học tiếp cùng chỗ. Tối giản Nhật Bản, một hành động chính, tranh đồng nhất. Bắt đầu từ 〜たい. Làm rõ biến đổi 見ます → 見たいです, giữ nháp khi đổi nói, viết tay cả câu và gõ. Hiển thị mạch lạc khi thiếu model hay quyền. Chỉ hoàn thành khi tự đặt câu đúng trong tình huống mới. Dữ liệu giả chỉ dùng trong test.

Giữ nguyên ID 90 mẫu. Chuẩn bị gói 10 mẫu được duyệt, mở rộng sau khi T05 đạt. Bàn giao manifest nội dung, nguồn và quyền hình ảnh, lỗi dễ nhầm, test widget, kích thước màn và ảnh chụp trạng thái bằng dữ liệu mẫu. Không đưa nội dung chưa duyệt thành nội dung chính thức. Không thay providers, domain, native, schema, pubspec hay lockfile khi chưa bàn giao quyền sửa. Không tự tải/cài, đẩy code, công bố, thay Figma gốc hoặc thao tác điện thoại.

Kiểm tra bộ lọc, đường quay về, font tiếng Việt và Nhật, bàn phím, cỡ chữ lớn và giảm chuyển động. Ghi bằng chứng và việc tiếp theo theo mẫu 06. Khi thấy thay đổi xung đột, giữ nguyên phần đó và tiếp tục hạng mục độc lập.
```

## Khi mở phiên tiếp theo

Đọc bản bàn giao mới nhất của đúng mốc. Đối chiếu file thật, nhánh, HEAD và kết quả từng Q. Tiếp tục từ công việc chưa đạt có đủ đầu vào. Không dùng từ “hoàn tất” cho việc mới soạn đặc tả hoặc mới biên dịch.
