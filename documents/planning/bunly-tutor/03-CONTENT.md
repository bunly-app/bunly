# 03 · Đề cương 10 mẫu và dữ liệu kiểm tra

**Đề xuất chờ duyệt.** ID, mẫu và cấp lấy từ [grammar.json](../../../assets/data/grammar.json). Cấp là nhãn nội bộ. Câu tiếng Nhật bên dưới là bản biên tập thử để duyệt, không đưa thẳng vào tập kiểm thử kín. Không đổi UUID hay thứ tự kho để tiện cho giao diện.

| Mẫu | ID hiện có | Mục tiêu | Luyện → chuyển cảnh | Yêu cầu mới | Một cách trả lời | Lỗi hoặc ý dễ nhầm |
|---|---|---|---|---|---|---|
| 〜たい · N5 | `10000000-0000-0000-0000-000000000002` | Muốn làm gì · V bỏ ます + たい | Rạp phim → quán ăn | Bạn muốn ăn gì? | うどんを食べたいです。 | 食べますたい → 食べたい |
| 〜つもりだ · N4 | `10000000-0000-0000-0000-000000000008` | Dự định · V thể từ điển / ない + つもりだ | Hẹn xem phim → kỳ nghỉ | Bạn dự định làm gì hè này? | 京都へ行くつもりです。 | 行きますつもり → 行くつもり |
| 〜てもいい · N5 | `10000000-0000-0000-0000-000000000004` | Xin phép · Vて + もいい | Chụp ảnh → thư viện | Xin phép dùng máy tính ở đây. | ここでパソコンを使ってもいいですか。 | 使うても → 使っても |
| 〜てはいけない · N5 | `10000000-0000-0000-0000-000000000005` | Cấm · Vて + はいけない | Không chụp ảnh → phòng thi | Nhắc bạn về quy định cấm dùng điện thoại. | スマホを使ってはいけません。 | 使ってもいい mang ý được phép |
| 〜なければならない · N4 | `10000000-0000-0000-0000-000000000006` | Bắt buộc · bỏ い của ない + ければならない | Mua vé → lớp học | Nói rằng bạn phải nộp bài hôm nay. | 今日、宿題を出さなければなりません。 | 出すなければ → 出さなければ |
| 〜なくてもいい · N4 | `10000000-0000-0000-0000-000000000007` | Không bắt buộc · ない thành なくてもいい | Vé miễn phí → câu lạc bộ | Nói rằng ngày mai không cần đến. | 明日は来なくてもいいです。 | 来てはいけない lại có nghĩa cấm đến |
| 〜たことがある · N4 | `10000000-0000-0000-0000-000000000001` | Trải nghiệm · Vた + ことがある | Leo núi → ẩm thực | Kể một món Nhật bạn từng ăn. | 納豆を食べたことがあります。 | 食べることがある có nghĩa khác |
| 〜ている · N5 | `10000000-0000-0000-0000-000000000003` | Đang làm · Vて + いる | Đợi tàu → sân trường | Bạn mình đang làm gì trong tranh? | 友達は本を読んでいます。 | 読みています → 読んでいます |
| 〜てから · N5 | `10000000-0000-0000-0000-000000000012` | Thứ tự · Vて + から | Xuống tàu → ở nhà | Bạn làm gì sau khi ăn tối? | 晩ご飯を食べてから勉強します。 | 食べるから nói về lý do |
| 〜ながら · N4 | `10000000-0000-0000-0000-000000000009` | Đồng thời · V bỏ ます + ながら | Đi dạo → học ở nhà | Diễn đạt vừa nghe nhạc vừa học. | 音楽を聞きながら勉強します。 | 聞くながら → 聞きながら |

## Đơn vị bàn giao cho từng mẫu

1. Một mục tiêu tiếng Việt, cấu trúc chuẩn, biến đổi từng bước và trường hợp ngoại lệ. Chỉ định rõ nghĩa đang dạy, ví dụ 〜ている trong bài này diễn tả hành động đang diễn ra, còn nghĩa trạng thái cần giải thích riêng.
2. Tối thiểu ba ví dụ Nhật–Việt có kiểm tra từ vựng, cách chia, sắc thái và tệp nghe hợp lệ nếu có. Thêm một cặp dễ nhầm. Kiểm tra cả kana, kanji, thể lịch sự, phủ định và trường hợp chủ ngữ bị lược. Không mặc định mọi cách viết khác đều sai.
3. Đề xuất ba ngữ cảnh cho mỗi mẫu, một lượt có hướng dẫn và hai đề độc lập khác tình huống. Mỗi đề ghi ý định, ràng buộc, ít nhất hai câu hợp lệ khi phù hợp, một câu lệch ý và một lỗi có lý do. Chỉ dùng câu mẫu để kiểm thử, tránh ép trùng chuỗi.
4. Chuẩn bị MCQ, điền khuyết, gõ và dịch Việt → Nhật. Gắn lỗi sai với phản hồi tiếng Việt. Với dịch, tách đúng ý, đúng mẫu và tự nhiên. Chỉ góp ý độ tự nhiên khi có cặp diễn đạt đã duyệt, còn lại ghi chưa đánh giá.
5. Ghi phiên bản nội dung, nguồn, quyền sử dụng, tình trạng duyệt và ngữ cảnh chưa dùng trong luyện. Người duyệt Nhật ngữ kiểm tra trước khi bật. Chưa đủ dữ liệu thì giữ ở chế độ tra cứu.

## Ví dụ phản biện cho 〜たい

| Dữ liệu | Kết quả mong đợi |
|---|---|
| 日本語を勉強したいです。 | Đáp án “Tôi muốn học tiếng Nhật”. Phương án nhiễu đề xuất “đang học”, “định học”, “đã từng học”. |
| うどんを食べたいです。／うどんが食べたいです。 | Chấp nhận cả hai trong ngữ cảnh quán ăn thích hợp. Tránh coi khác trợ từ là sai mặc định. |
| すしをたべたいです。 | Kiểm tra cách viết kana sau chuẩn hóa. |
| 映画を見たいです。 khi hỏi món ăn | Đúng dạng, lệch ý. Nhắc quay lại chủ đề mà không trừ ngữ pháp. |
| 何も食べたくないです。 | Phủ định có nghĩa. Giữ từ phủ định khi nhận dạng, kiểm tra đề có chấp nhận từ chối hay không. |
| 食べたいです。 khi tranh không chỉ món | Có thể đúng ngữ pháp nhưng thiếu thông tin. Hỏi món nào thay vì chấm sai. |

## Hợp đồng nội dung đề xuất

- Gói mẫu gồm grammarId, contentVersion, objectiveVi, transformationSteps, contrastIds, exampleIds, sceneIds, assetRefs và reviewStatus.
- Tình huống gồm sceneId, contextFamily, taskType, promptVi, promptJa tùy chọn, targetIntent, allowedMeanings, hintLevels, approvedExamples, counterexamples, fallbacks và illustrationId. Đề tự lập không để lộ câu trả lời trong ảnh, phụ đề, TTS hoặc mô tả trợ năng.
- Kiểm tra tự động ID duy nhất, liên kết tồn tại, không trùng đề giữa luyện và tự lập, không thiếu giấy phép tài nguyên, không hiện gói nháp. Nếu catalog connected dùng ID khác, vô hiệu hóa gói không khớp và ghi chẩn đoán phi cá nhân. Không tự ánh xạ bằng chuỗi gần giống.
- Số liệu khảo sát [practice_questions.json](../../../assets/data/practice_questions.json) có 90 MCQ và 90 cloze. Có 12 MCQ dùng phương án “Một lời chào khi gặp mặt.”. Giữ lịch sử theo phiên bản khi sửa đề đã dùng. Không đẩy sửa đổi lên Supabase từ bản nháp.
