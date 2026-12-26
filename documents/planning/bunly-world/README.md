# Bunly World · Harumachi trên Android

Mục tiêu của phiên bản đầu là để người học tự dùng lại một mẫu trong bối cảnh khác. Người thích khám phá có thể đi thẳng tới bất kỳ địa điểm nào. Người muốn có chỉ dẫn mở Sổ phố. Hai cách chơi dùng chung bài của Cốm.

## Kịch bản bảo vệ

1. Ở Học mở 〜たい và vào quán mì. Nghe Sumi, bấm loa cạnh một đáp án rồi chọn うどんを食べたいです。 Chỉ ra rằng gọi món thành công vẫn đang ở bước luyện.
2. Bấm Học tiếp với Cốm để tự đặt câu với đề kế tiếp. Trở lại World, chọn Sổ phố → Nao, dừng giữa đường và thử joystick. Đến ga, chọn câu nói muốn đi Kyoto. Điều kiện mở lễ hội là vận dụng đúng ở lượt mới chưa xem mẫu.
3. Tìm Toma, kể trải nghiệm đi tàu để lấy kỷ niệm. Ra quảng trường xem hoa cùng Aoi. Mở Sổ phố và phân biệt số cư dân đã gặp với số mẫu thực sự đạt.
4. Đổi giờ trong Đi đến, ghé nhà Cốm. Đổi giờ để thử tình huống theo buổi. Quan hệ với Hana chỉ tăng khi gặp đúng vào ngày thực khác.

## Phân công và điều kiện kiểm tra

| Phần | Nơi tiếp tục | Điều kiện giữ khi thay đổi |
|---|---|---|
| Cảnh 3D | Codex · tool/world/src/main.ts, ramen.ts, town.ts | Camera theo sau và xoay được. Bảy điểm có đường đi. Dừng tự đi khi có thao tác tay. Giảm chuyển động và chi phí vẽ khi chậm. |
| Android | Codex · android/app/src/main/kotlin/app/bunly/bunly/world | Đóng gói cảnh trong APK. Khi lỗi vẽ, người học vẫn có thể làm bài. Chặn lệnh sai phiên. Không chuyển câu trả lời vào cảnh. |
| Học tập | Codex · lib/features/world/domain và lib/features/practice/domain | Dùng chung bộ chấm. Kiểm tra câu sai ý, gợi ý, vận dụng độc lập và lượt quay lại. Mỗi tình huống phải có đúng một phương án được chấp nhận và câu gõ được trong world_keyboard_test.dart. |
| Điều hướng | Antigravity · lib/features/world/presentation | Giữ một tab World, đường quay về Học, nút đi tới và lựa chọn tự khám phá. Kiểm tra bàn phím, chữ lớn và nền sáng/tối. |
| Kỷ niệm | Codex · lib/features/world/data/local_journal.dart | Ghi cùng giao dịch với tiến độ. Kiểm tra mở lại, lỗi ghi, trùng ngày, tách hồ sơ. |
| Kiểm tra nội dung | Antigravity · test/domain và test/presentation | Kiểm tra toàn bộ 17 tình huống, cả ba hành trình và điều kiện giờ. Ghi riêng kết quả trên máy thật. |

## Điểm bàn giao

Nhánh codex/bunly-world từ 0c3b1b3. Đây là bản xem trước Android bật bằng cờ, dữ liệu demo cục bộ. Không cần Supabase. Các nhân vật phản hồi theo kịch bản và bộ chấm của Bunly. Phạm vi này chưa có đối thoại giọng nói liên tục.

- [Cách build, bảng địa điểm và kịch bản kiểm thử](../../../tool/world/README.md)
- [Kết quả thực tế theo từng APK](../../../tool/world/A11.md)
- [Nghiên cứu tham khảo](../RESEARCH-AIMHIGHER-VIRTUAL-WORLD.md)

Đã chạy trọn Chuyến tàu đầu tiên trên A11 ở hồ sơ TEST. Trước khi phát hành rộng, chạy tiếp Bữa trưa cùng bạn và Dạo phố cuối tuần trên hồ sơ thử, đối chiếu Khăn gói cơm và Thẻ thư viện. Đo lại năm lượt mở và 60 giây đi trên đúng APK định phát hành. Kiểm tra chế độ máy bay khi chủ máy cho phép. Không suy ra hiệu năng bản mới từ số đo bản cũ.
