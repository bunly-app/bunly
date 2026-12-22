# 06 · Lộ trình thực hiện và bàn giao

**Đề xuất phân việc.** Codex phụ trách tích hợp, domain, Android và xác minh. Antigravity phụ trách giao diện, học liệu và kiểm thử giao diện. Đây là phân công cho các phiên làm việc sau phê duyệt. Không có agent nào được tự triển khai hạ tầng hoặc chạy hộp thoại cấp quyền trên điện thoại.

## Thứ tự và đầu ra

| Mã | Chủ trì | Phụ thuộc | Đầu ra và điều kiện chuyển bước |
|---|---|---|---|
| T00 | Codex | Duyệt kế hoạch | Ghi nhánh, HEAD, thay đổi sẵn có, phiên bản công cụ, năng lực Android, cache model và vùng file. Chốt hợp đồng [04](04-ARCH.md). Bàn giao ID và mẫu trạng thái cho Antigravity. |
| T01 | Antigravity | T00 | Soạn gói 〜たい, ba tình huống, hai trả lời khác nhau mỗi đề, bộ tranh mẫu và manifest. Duyệt nội dung trước khi mở cho người học. |
| T02 | Codex | T00 | Thử khả năng voice offline trên A11 bằng mẫu được phép. Ghi ABI, RAM, độ trễ, thiếu model hoặc quyền. Thiếu thành phần thì đánh dấu chặn Voice, tiếp tục T03 bằng gõ. |
| T03 | Codex | T00, giao kèo T01 | Domain một bài, chấm theo mục tiêu, chọn ngữ cảnh mới, trạng thái nháp, lưu kết quả một lần. Kiểm thử đạt, lệch ý, hỗ trợ, không chắc và gửi trùng. |
| T04 | Antigravity | T00, T01 | Học, Sổ học và Tiến độ, chi tiết một mẫu, giọng đọc minh họa nếu có, khung nhập chung. Kiểm thử với dữ liệu giả trong test, cỡ chữ lớn và back. Không hiển thị dữ liệu giả như kết quả thật. |
| T05 | Codex | T03, T04 | Nối providers với bài 〜たい. Chạy trọn lượt gõ → sửa → đề mới → mở lại. Kiểm tra cả 80 mẫu nền, không làm mất dữ liệu cũ. |
| T06 | Codex | T02, T05 | Tích hợp nhận giọng theo lượt khi có bằng chứng, viết tay nguyên câu và chặn mạng. Đổi phương thức, hủy, callback muộn, sửa chữ. Ghi rõ hạng mục nào chưa đạt. |
| T07 | Antigravity | T05, duyệt danh sách | Mở rộng theo lô 3 + 3 + 3 mẫu sau 〜たい. Mỗi lô có test nội dung, ảnh đúng giấy phép, đề chuyển ngữ cảnh độc lập. |
| T08 | Codex | T05, dữ liệu T07 đã duyệt | Huấn luyện, đối chứng với luật, công bố tập tách và chất lượng từng nhãn. Bật thử model chỉ sau khi đạt tiêu chí [05](05-ML.md). |
| T09 | Codex | T05, có ảnh chuẩn | So sánh OCR trên ảnh thật ngoài bộ tinh chỉnh. Đường từ kết quả đã sửa đến đúng mẫu và tự đặt câu. |
| T10 | Cả hai, Codex tổng hợp | T06–T09 | Hồ sơ [07](07-QA.md), kiểm tra hồi quy, kết quả thật từng nền tảng, lỗi còn mở và quyết định phát hành riêng. Không gắn nhãn đủ 10 mẫu khi có lô chưa duyệt. |

**Điểm kiểm tra đầu tiên** là T05. Một mẫu phải chạy xuyên suốt bằng gõ ngay cả trong trường hợp Voice bị chặn. Đây là mốc kiểm tra thiết kế. Bản đầy đủ vẫn cần bằng chứng cho Voice, nét viết, OCR, mô hình và 10 mẫu.

## Vùng file và phối hợp

- Codex giữ quyền tích hợp ở lib/app/providers.dart, domain, data, android, migration, pubspec và lockfile. Antigravity giữ app_shell.dart, bunly_theme.dart, presentation, học liệu mới, test widget. Nếu hai bên cần cùng file, bên đang sở hữu hoàn tất và bàn giao trước.
- Mỗi lần bắt đầu, xem diff và untracked. Làm trên checkout hiện tại, giữ nguyên phần sửa của người khác. Không reset, stash, ghi đè, commit hay push trong phạm vi kế hoạch. Không đổi dữ liệu đã phát hành để dựng demo.
- Nếu một agent chạy, làm theo thứ tự phụ thuộc. Nếu hai phiên cùng chạy, T01 và T02 có thể song song. Chỉ một bên chạy build và thao tác A11 tại một thời điểm. Dùng phiên bản hợp đồng chung, không tự đổi field.
- Nhật ký đề xuất đặt trong documents/development/autonomous-run theo quy ước sẵn có khi triển khai. Mỗi task một mục. Không đưa dữ liệu cá nhân vào repo.

## Mẫu bàn giao có thể sao chép

```text
Mã việc / chủ trì / thời điểm / HEAD / trạng thái cây làm việc
Trạng thái     Chưa làm | Đang làm | Bị chặn | Chờ kiểm tra | Đã kiểm chứng
Quyết định     Yêu cầu nào đã chốt, đề xuất nào còn cần duyệt
Phạm vi        File đã chạm, file giữ nguyên, giao kèo thay đổi
Bằng chứng     Lệnh, mã thoát, kết quả, đường dẫn log đã lọc
Thiết bị       Nền tảng, mode, ABI, model, kết nối, trạng thái màn hình
Còn thiếu      Hạn chế và điều kiện tháo chặn
Việc tiếp      Mã task và hành động cụ thể đầu tiên
```

**Điểm cần con người tham gia.** Duyệt danh sách 10 mẫu, chất lượng Nhật ngữ và tranh mẫu. Xác nhận nguồn và quyền sử dụng trước khi lấy thêm model, font hoặc dữ liệu. Người tham gia tự quyết định dùng mic. Nếu không có quyền, kiểm thử giả lập ở lớp adapter, ghi chưa kiểm chứng âm thanh thực. Không dùng thiếu quyền để dừng công việc độc lập.
