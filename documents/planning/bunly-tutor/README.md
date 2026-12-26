# Bunly · Gia sư ngữ pháp trên điện thoại

**Bộ bàn giao cho Codex và Antigravity · kế hoạch đã duyệt, đang triển khai.** Mốc khảo sát là nhánh `dev`, HEAD `30bf283` cùng các thay đổi chưa commit tại lúc khảo sát. Xem [điểm dừng và bằng chứng](09-HANDOFF.md) trước khi chạy. Kết quả bản thử không thay cho nghiệm thu.

Người học mở **Học**, chọn một mẫu, hiểu qua một ví dụ, tự đặt câu và thử lại trong ngữ cảnh mới. Sau một phút, họ cần biết mình vừa học gì và có thể làm gì tiếp theo.

| Đọc theo thứ tự | Dùng để quyết định |
|---|---|
| [01 · PRD và quyết định](01-PRD.md) | Năng lực cần đạt, phạm vi, trạng thái và ngoại lệ |
| [02 · Giao diện và minh họa](02-UI.md) | Ba tab, bố cục A11, tương tác và hệ thống hình ảnh |
| [03 · Nội dung 10 mẫu](03-CONTENT.md) | Đề xuất cụ thể, câu kiểm thử, dữ liệu cần biên soạn |
| [04 · Kiến trúc](04-ARCH.md) | Hợp đồng Dart, tích hợp Android, tách dữ liệu riêng |
| [05 · Mô hình và thí nghiệm](05-ML.md) | Voice, viết tay, OCR, huấn luyện và đánh giá |
| [06 · Công việc và bàn giao](06-DELIVERY.md) | Thứ tự, phân quyền sửa file, mốc dừng |
| [07 · Nghiệm thu](07-QA.md) | Kịch bản, lệnh kiểm tra và hồ sơ bằng chứng |
| [08 · Lệnh giao việc](08-GOAL.md) | Prompt riêng để khởi động từng agent khi được duyệt |
| [09 · Điểm dừng](09-HANDOFF.md) | Bản thử đã chạy, bằng chứng và việc tiếp theo |
| [10 · Phiếu duyệt tiếng Nhật](10-REVIEW.md) | Bốn đề, câu được nhận và quy tắc của từng bài |
| [11 · Đánh giá gia sư](11-EVALUATION.md) | Cách đo và kiểm soát trùng dữ liệu |
| [12 · Nhận chữ in](12-OCR-MODEL.md) | Nguồn dữ liệu mở, tái lập huấn luyện và giới hạn của bộ gợi ý |

## Trước khi bắt đầu

- Bản quyết định của chủ sản phẩm và tin nhắn mới nhất xác định phạm vi. Bộ này chứa đủ yêu cầu để làm việc khi agent không có quyền xem Page. Đối chiếu [quy tắc repo](../../../AGENTS.md), [PRD tổng](../PRD-BUNLY-Full-Function-Baseline.md), [phân công nền](../BASELINE-DELIVERY-OWNERSHIP.md), [ma trận hạ tầng](../../development/INFRASTRUCTURE-SETUP-MATRIX.md), [M2](../PRD-M2-Architecture-Base.md), [hướng dẫn](../../development/GETTING_STARTED.md) và [kiến trúc](../../development/ARCHITECTURE.md). Dùng [kiến thức học phần](../../../CROSS_PLATFORM_CAPSTONE_KNOWLEDGE_PACK.md) để đối chiếu tiêu chí bảo vệ.
- **Đã chốt** là yêu cầu sản phẩm. **Đề xuất** là phương án tổ chức công việc, 10 mẫu cụ thể, nền tảng nhận dạng, định dạng dữ liệu và ngưỡng đo. Các đề xuất có thể đổi theo kết quả hoặc phản hồi, ghi lý do trong bàn giao. Chỉ ghi nhận các kết quả có bằng chứng tại 09.
- **Điểm vào cho agent** là [09](09-HANDOFF.md), sau đó đối chiếu [06](06-DELIVERY.md). Làm một bài hoàn chỉnh với 〜たい trước khi nhân rộng. Không tải model hay gói phần mềm, bật mic, mở ảnh riêng, đẩy code, tạo release hoặc sửa hạ tầng chỉ vì tài liệu nhắc tới chúng.
- Cập nhật bằng chứng theo đúng phiên bản đã chạy. Không lấy báo cáo M2 hoặc bản demo đã phát hành làm bằng chứng cho gia sư mới.
