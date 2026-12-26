# Kiểm tra dữ liệu trước khi thử bộ phân loại lỗi

**Trạng thái** · Có công cụ kiểm tra và so sánh bằng dữ liệu giả. Chưa có tập câu tiếng Nhật được người duyệt xác nhận, trọng số tự huấn luyện hoặc điểm chất lượng thực. Công cụ không đọc cơ sở dữ liệu Bunly. Không đưa âm thanh, nét bút, ảnh hay câu của người học vào đây.

## Duyệt độc lập

Đọc [phiếu 40 tình huống](10-REVIEW.md). Với mỗi bài, kiểm tra nghĩa của yêu cầu, độ tự nhiên của từng câu, dạng phủ định, trường hợp câu đúng ngữ pháp nhưng sai ý, ít nhất một đáp án ngoài danh sách và một cách dễ nhầm. Ghi ngày, người duyệt, mã bản nội dung và yêu cầu sửa vào từng dòng bên dưới. Không dùng câu từ phiếu làm bài kiểm tra kín.

| Mẫu | Tình huống cần phân biệt | Trạng thái | Ngày, người duyệt và phiên bản |
|---|---|---|---|
| 〜たい | Muốn và không muốn | Chờ duyệt | — |
| 〜てもいい | Xin phép và thông báo cấm | Chờ duyệt | — |
| 〜てはいけない | Cấm và cho phép | Chờ duyệt | — |
| 〜つもりだ | Dự định và mong muốn | Chờ duyệt | — |
| 〜たことがある | Từng trải qua và một sự kiện quá khứ | Chờ duyệt | — |
| 〜ている | Đang làm và trạng thái kết quả | Chờ duyệt | — |
| 〜てから | Thứ tự hai hành động | Chờ duyệt | — |
| 〜なければならない | Bắt buộc và tùy chọn | Chờ duyệt | — |
| 〜なくてもいい | Không cần và không được phép | Chờ duyệt | — |
| 〜ながら | Hai việc cùng chủ thể và hai chủ thể khác nhau | Chờ duyệt | — |

## Hợp đồng đánh giá

Chỉ gán nhãn sau khi duyệt. Khóa phiên bản tham chiếu trước khi thử mô hình. Giữ câu gốc và các biến thể cùng nhóm, kể cả khi thay danh từ hoặc đổi lối viết. Tách nhóm gần 70/15/15. Chỉ dùng tập dev để chọn ngưỡng. Lưu riêng mã phiên bản mô hình, ngưỡng, seed và phiên bản luật đã dùng.

Tệp `reviewed.json` là danh sách các đối tượng có đủ trường sau.

| Trường | Ý nghĩa |
|---|---|
| id, grammarId, stage | Mã câu duy nhất, UUID bài và mã đề theo thứ tự weekend, cafe, station, shop |
| answer, verb, contextFamily | Câu biên soạn, động từ gốc và họ tình huống |
| groupId, templateId | Cùng câu gốc thì chung groupId. Cùng khung chỉ đổi danh từ thì chung templateId, kể cả khác nhóm. |
| origin, rights, reviewed, reviewer | authored hoặc synthetic, quyền sử dụng, true, mã người duyệt |
| gold, explanation | Nhãn đã duyệt và lý do. correct là đạt, ending là sai dạng nối, missing là thiếu mẫu, different là sai ý và clarify là cần làm rõ. |
| split | train, dev hoặc test |

Tệp `predictions.json` là đối tượng ánh xạ từ id của mỗi câu test sang nhãn sau khi kết hợp mô hình với luật. Ghi `abstain` cho mọi lần từ chối. Không bỏ câu khó. Không gắn nhãn từ kết quả do Bunly tự chấm.

```powershell
dart tool/tutor/evaluate.dart reviewed.json predictions.json
```

Công cụ chạy luật Bunly trên chính những câu test này. Báo cáo gồm số lượng từng tập, các mẫu thiếu nhãn hoặc thiếu động từ mới, ma trận với dòng là đáp án và cột là dự đoán, F1 từng nhãn, macro-F1 trên các nhãn có mẫu chuẩn, độ phủ, tỷ lệ từ chối, tỷ lệ bắt lỗi oan trên câu đúng và tỷ lệ cho qua câu chưa đạt. Từ chối làm giảm recall, không tính là bắt lỗi oan. Khi thiếu mẫu số, tỷ lệ tương ứng là null.

Nếu còn thiếu nhãn hoặc động từ mới, chưa dùng kết quả để ra quyết định. Người duyệt cần đối chiếu thủ công quyền sử dụng và tính độc lập giữa nhóm. Công cụ chỉ kiểm tra metadata, trùng câu sau chuẩn hóa của Bunly và trùng khóa nhóm. Chưa có nhận dạng tự động mọi biến thể tương đương. Theo [05](05-ML.md), chỉ cân nhắc bật mô hình khi cải thiện so với luật mà không tăng tỷ lệ bắt lỗi oan.
