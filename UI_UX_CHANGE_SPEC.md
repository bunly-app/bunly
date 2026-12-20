# Bunly · Đặc tả thay đổi UI/UX — Minimal Learning

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 1.0 · Đặc tả thiết kế, chưa triển khai và chưa nghiệm thu |
| Mốc đối chiếu | Nhánh `dev`, commit `d232693` |
| Người dùng chính | Người Việt học tiếng Nhật N5 và N4 |
| Đã chốt | Minimal Learning, bốn màu tại mục 3 và hai quyết định Q1–Q2 tại mục 2 |
| Cách đọc | Mỗi mã thay đổi đi kèm kết quả cần kiểm tra. Áp dụng thêm các tiêu chí chung ở mục 5–7 cho mọi màn liên quan. |

## 1. Mục tiêu và phạm vi

Hành trình ưu tiên là **gặp câu Nhật → sửa và xác nhận → hiểu mẫu ngữ pháp → lưu → luyện → ôn → xem tiến độ**. Người học cần nhận ra việc tiếp theo ngay khi mở màn hình, đọc được câu gốc và biết dữ liệu đang ở trên máy hay đã đồng bộ.

| Mục tiêu | Vấn đề ở mốc đối chiếu | Dấu hiệu cải thiện |
|---|---|---|
| Giảm thời gian tìm hành động | Nhiều thẻ, nhãn và nút mạnh ngang nhau. Lối vào quét câu nằm sâu. | Mỗi vùng thao tác có tối đa một nút chính. Từ Hôm nay mở được màn nhập câu bằng một lần chạm. |
| Đọc hiểu trong ngữ cảnh | Câu Nhật bị thu hẹp bởi thẻ lồng nhau. Phần trăm độ khớp dễ bị hiểu thành điểm bài làm. | Đọc được toàn bộ câu, nhận ra cụm khớp, nghĩa và nguồn kết quả. |
| Tránh hiểu nhầm về tiến độ | Tiêu đề lấy cấp độ hồ sơ nhưng tổng đếm toàn kho. Một số màn gộp đang tải, lỗi và rỗng. | Tiêu đề đúng tập dữ liệu. Chỉ báo 0 sau khi tải thành công. |
| Bảo vệ thao tác và dữ liệu | Hai giới hạn ký tự không ghi rõ phạm vi. Hàng đợi bằng 0 có thể vẫn có xung đột. | Người học biết hành động nào khả dụng, hậu quả khi rời màn và trạng thái lưu thực tế. |

**Trong phạm vi** gồm màu, chữ, khoảng cách, bố cục, nhãn, thứ tự ưu tiên nút, trạng thái và khả năng tiếp cận của các màn ở mục 4. Tái sử dụng dữ liệu, đường đi và thao tác hiện có. Màn mở rộng E1 chỉ được chỉnh phần giao diện đã tồn tại.

**Ngoài phạm vi** gồm sửa PRD, thay nội dung hoặc cấp độ của mẫu, thay thuật toán gợi ý, OCR, phân tích, tính điểm, lịch ôn, giới hạn, chính sách AI, quyền tài khoản và giải quyết xung đột. Không thêm tab, nhắc học, trả phí, điểm thưởng, chấm phát âm, lưu nháp lâu dài, lịch sử mới, thư viện, font đóng gói, schema hay dịch vụ mới. Không triển khai hoặc thay đổi cấu hình môi trường.

### Căn cứ và giới hạn bằng chứng

- [PRD tổng thể](documents/planning/PRD-BUNLY-Full-Function-Baseline.md), [PRD M2](documents/planning/PRD-M2-Architecture-Base.md) và [PRD M3](documents/planning/PRD-M3-AI-Offline-Testing.md) giữ nguyên hiệu lực. Đặc tả này không thay thế điều kiện nghiệm thu sản phẩm.
- [Figma Bunly](https://www.figma.com/design/39hHCJ2CmxZNbe5NAUd6sA/Bunly?node-id=0-1) là tham chiếu về luồng và bố cục, đặc biệt nhóm Hôm nay, Tra cứu, S08, S11 và S12. Giữ cách đánh dấu câu nguồn. Dùng bảng màu mới đã chọn thay cho nền xanh cũ. Lấy số lượng, cấp độ và trạng thái từ ứng dụng.
- Audit trực tiếp trước đó dùng Android dọc, theme sáng, demo và xem trước xác thực. Các trường hợp Dark Mode, TalkBack, OCR thật, AI, đồng bộ và lỗi sau nộp bài cần kiểm chứng riêng. Ký hiệu **QS** trong bảng là quan sát từ audit, **Mã** là nhận định từ source hoặc điều kiện cần kiểm tra. Các cột yêu cầu và nghiệm thu đều mô tả đích thiết kế.
- [Ma trận hạ tầng INF-17](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md), [phân công và review](documents/planning/BASELINE-DELIVERY-OWNERSHIP.md) và [checklist môn học](CROSS_PLATFORM_CAPSTONE_KNOWLEDGE_PACK.md) hỗ trợ tổ chức kiểm thử. Không suy diễn trạng thái vận hành từ tài liệu kế hoạch.

## 2. Quyết định đã xác nhận và giới hạn thay đổi

| Mã | Chênh lệch cần xử lý | Quyết định người dùng đã xác nhận | Điều kiện nghiệm thu |
|---|---|---|---|
| Q1 | Audit đề xuất rút gọn “Ví dụ chuẩn · 98%”. M3-FR-03 yêu cầu mức tin cậy. | Giữ số với nhãn **Độ khớp trên máy** và giải thích ngắn ngay cạnh kết quả. | Khi nguồn trả 98%, hiện “Độ khớp trên máy · 98%” và “Con số này cho biết mức khớp với mẫu trong kho. Đây không phải điểm bài làm.” Khi thiếu số, không gán 0% hay 98%. |
| Q2 | Ở chế độ kết nối, nút chính hiện chọn theo cấu hình AI. M3-FR-04 ưu tiên xử lý trên máy khi ngoại tuyến hoặc hết lượt. | **Ưu tiên nút trên máy khi đã xác định mất mạng hoặc hết lượt**, giữ hai hành động riêng. | Kiểm tra toàn bộ bảng quyết định tại mục 4.3. Thay thứ tự và độ nổi bật, không hoán đổi callback dưới cùng một nhãn, tự gửi yêu cầu hoặc tự chuyển kết quả. |

Các điểm dưới đây **không được xử lý bằng thay đổi nghiệp vụ trong đợt UI**.

| Trường hợp | Xử lý trong đặc tả | Ranh giới cần xác nhận trước nếu muốn mở rộng |
|---|---|---|
| B-FR-09 muốn gợi ý theo mục tiêu. [TodayScreen](lib/features/learning/presentation/today_screen.dart) có nhánh dùng `data.points.first`. | Ghi “Khám phá thêm” và cấp độ thực. Không gọi mẫu khác cấp là bài thuộc lộ trình cá nhân. | Thay cách chọn hoặc lọc mẫu cần quyết định riêng. Đổi nhãn không chứng minh đã đạt yêu cầu cá nhân hóa. |
| Nút mô phỏng xung đột có thể thay thao tác chờ của ghi chú trong [repository](lib/features/learning/data/local_learning_repository.dart). | Không dùng nút để tạo dữ liệu kiểm thử trên hồ sơ thật. Kiểm tra giao diện xung đột bằng dữ liệu thử cô lập. | Chưa phê duyệt xóa, di chuyển hoặc đổi điều kiện hiển thị công cụ kiểm thử. Ghi nhận rủi ro trước phát hành. |
| Trạng thái ngoại tuyến hoặc đã đồng bộ có thể thiếu tín hiệu xác thực. | Hiển thị trạng thái chưa xác định. Không suy ra mất mạng từ timeout hoặc sao lưu từ số mục chờ. | Nếu thiếu dữ liệu để đạt Q2 hoặc M3-FR-06, đánh dấu phần đó bị chặn và xin xác nhận trước khi mở rộng nguồn trạng thái. |

Nếu xuất hiện xung đột khác, ghi mã PRD, hành vi hiện tại, tác động và phương án đề nghị. Dừng riêng thay đổi liên quan đến khi người dùng xác nhận. Không tự sửa PRD hoặc coi thiết kế là phê duyệt thay đổi nghiệp vụ.

## 3. Hệ thống thiết kế Minimal Learning

### 3.1. Màu sắc

Bốn màu do người dùng chọn tạo nhận diện chính. Giữ màu trung tính, màu lỗi và cảnh báo của theme cho chữ, nền tối và trạng thái có ý nghĩa. Đây là quy ước áp dụng vào [bunlyTheme và BunlyTones](lib/app/bunly_theme.dart).

| Mã | Màu | Vai trò ở chế độ sáng | Vai trò ở chế độ tối | Nghiệm thu |
|---|---|---|---|---|
| C1 | `#FFF7DD` · Kem | Nền trang, thẻ nội dung trắng nếu cần tách nhóm | Điểm nhấn nhỏ trong vùng đọc, giữ nền trang tối | Không phủ nền kem toàn màn hình tối. Dòng OCR cần kiểm tra có nhãn và dấu cảnh báo riêng, không hòa vào nền kem. |
| C2 | `#B4DEBD` · Xanh lá nhạt | Nền cụm ngữ pháp khớp và mục đang chọn | Giữ mảng nhấn nhỏ với chữ tối hoặc dùng làm nét nhấn trên nền tối | Cụm khớp có thêm gạch chân. Mục chọn có dấu chọn hoặc chỉ báo vị trí và ngữ nghĩa được chọn. |
| C3 | `#91C4C3` · Xanh ngọc | Nền thông tin hỗ trợ, bộ lọc đang áp dụng | Biểu tượng hoặc đường chỉ báo trên nền tối | Bộ lọc ghi rõ giá trị và có cách bỏ chọn. Không dựa vào khác biệt xanh lá và xanh ngọc để truyền nghĩa. |
| C4 | `#80A1BA` · Xanh lam | Nền nút hành động chính | Nền nút chính với chữ tối | Nút có nhãn động từ, viền tối đủ rõ trên nền sáng. Không dùng chữ trắng trên màu này. |

**C5 · Độ tương phản.** Với màu đặc, tỷ lệ tính từ độ chói tương đối sRGB như sau. Đây là phép tính cho cặp màu, chưa phải kết quả kiểm thử màn hình.

| Màu chữ | Kem | Xanh lá nhạt | Xanh ngọc | Xanh lam |
|---|---:|---:|---:|---:|
| `#111E16` hiện có | 16,05∶1 | 11,57∶1 | 8,92∶1 | 6,33∶1 |
| `#FFFFFF` | 1,07∶1 | 1,49∶1 | 1,93∶1 | 2,72∶1 |

Dùng `#111E16` cho chữ và icon trên bốn nền đặc. Giữ nền tối `#0E1711`, bề mặt `#132018` và chữ sáng `#E3F1E6` trên nền tối. Nền nút xanh lam so với nền kem chỉ đạt 2,54∶1, vì vậy dùng viền `#111E16` để xác định ranh giới. Kiểm tra lại màu sau khi pha alpha, nhấn, chọn và lấy tiêu điểm. Chữ nội dung đạt tối thiểu 4,5∶1, đường biên cần thiết, icon chức năng và chỉ báo tiêu điểm đạt 3∶1 so với nền kề.

### 3.2. Chữ, bố cục và điều khiển

| Mã | Quy tắc | Nghiệm thu |
|---|---|---|
| D1 | Dùng Material `TextTheme` và fallback `Noto Sans JP`, `Noto Sans` hiện có. Cỡ cơ sở theo sp ở tỷ lệ 1,0 gồm tiêu đề 26–28, đề mục 18–20, mẫu Nhật 24–28, câu Nhật 20–22, thân bài và nút 16, chú thích 14. | Hiển thị đủ dấu Việt, kana, kanji và dấu câu. Câu Nhật có chiều cao dòng khoảng 1,5 lần cỡ chữ. Kiểm tra font thực tế trên Android, không ép nhỏ chữ để vừa một dòng. |
| D2 | Lề ngang 16 dp trên điện thoại, đệm nhóm 16, khoảng cách nội nhóm 8–12, giữa nhóm 24. Bo góc nút 12 và thẻ 16 dp. Ưu tiên tiêu đề và khoảng trắng thay cho thẻ lồng thẻ. | Kiểm tra ở cỡ chữ chuẩn. Một nhóm có tối đa một lớp thẻ bao ngoài. Nền đánh dấu câu và cảnh báo cục bộ được phép nằm trong nhóm. |
| D3 | Dùng nút đặc cho hành động chính, nút viền hoặc chữ cho hành động phụ, chip cho lọc và nhãn tĩnh cho trạng thái. | Trong cùng một nhóm không có hai nút đặc cạnh tranh. Trạng thái bận có nhãn động từ và khóa thao tác trùng. Nút tối thiểu 52 dp chiều cao, cho phép tăng theo chữ. |

## 4. Danh sách màn hình, yêu cầu và tiêu chí nghiệm thu

Mỗi hàng là một thay đổi có thể kiểm tra độc lập. Các tên trong liên kết là màn hình hoặc widget thực tế. Các biến thể dùng chung file không yêu cầu tạo route mới.

### 4.1. Khởi động, điều hướng và tài khoản · B-FR-01, B-FR-13

| Mã và vị trí | Hiện trạng | Thiết kế yêu cầu | Nghiệm thu |
|---|---|---|---|
| A01 · [BunlyApp](lib/app/bunly_app.dart) | Mã · Có khôi phục phiên, chờ lâu và lỗi. | Logo, một dòng “Đang mở Bunly…” và trạng thái tải. Khi chậm dùng lựa chọn hiện có, lỗi có “Thử lại”. | Giả lập tải nhanh, chậm, lỗi rồi thành công. Chỉ hiện màn phù hợp phiên sau khi xác định tài khoản, không ló dữ liệu người trước. |
| A02 · [AppShell](lib/app/app_shell.dart) | QS · Điều hướng bốn tab đã hoạt động. | Giữ đúng thứ tự Hôm nay, Tra cứu, Sổ học, Tiến độ và lối vào hồ sơ. Tab đang chọn có nhãn và chỉ báo. | Đổi tab rồi quay lại còn bộ lọc và vị trí cuộn. Chạm lại tab hiện tại cuộn về đầu. Back từ chi tiết trả đúng màn gọi. |
| A03 · [AuthScreen · Đăng nhập](lib/features/auth/presentation/auth_screen.dart) | QS · Preview có mã nội bộ và nhiều hướng dẫn. | Một tiêu đề, email, mật khẩu có hiện/ẩn, đăng nhập, quên mật khẩu và đăng ký. Ghi “Xem trước · Chưa kết nối máy chủ” khi đúng mode. | Nhập sai hiện lỗi sát trường, giữ email. Gửi một lần khi bấm nhanh. Không hiện mã S01–S04 trong nội dung học viên. |
| A04 · [AuthScreen · Đăng ký](lib/features/auth/presentation/auth_screen.dart) | QS · Lặp quy tắc mật khẩu. | Gộp hướng dẫn một lần, phân biệt mật khẩu và xác nhận. Giữ khả năng dán. | Hai giá trị khác nhau báo đúng trường. Lỗi không báo tạo tài khoản thành công. Thành công chuyển đúng bước theo phản hồi hiện có. |
| A05 · [EmailVerificationScreen](lib/features/auth/presentation/email_verification_screen.dart) | QS · Gửi lại nổi bật hơn bước đi tiếp. | Đặt hướng dẫn kiểm tra email trước hành động về đăng nhập. Gửi lại là thao tác phụ có trạng thái chờ. | Thử gửi lại đang bận, bị giới hạn, thành công và lỗi. Nút về đăng nhập không tự đánh dấu email đã xác minh. |
| A06 · [ForgotPasswordScreen](lib/features/auth/presentation/forgot_password_screen.dart) | QS · Preview có thể khiến người dùng chờ email thật. | Ghi rõ preview trước khi gửi, dùng phản hồi trung tính trong chế độ kết nối. | Preview không hứa gửi thư. Chế độ kết nối giữ quy tắc hiện tại về địa chỉ và giới hạn yêu cầu. |
| A07 · [ResetPasswordScreen](lib/features/auth/presentation/reset_password_screen.dart) | Mã · Có phản hồi mô phỏng. | Hiện yêu cầu mật khẩu, xác nhận, liên kết không hợp lệ hoặc hết hạn nếu được trả về và đường quay lại. | Lỗi không báo đã đổi mật khẩu. Thành công preview ghi rõ “Mô phỏng”. Không hiển thị token hoặc mật khẩu trong thông báo. |

### 4.2. Hôm nay và kho ngữ pháp · B-FR-02–04, B-FR-08–09

| Mã và vị trí | Hiện trạng | Thiết kế yêu cầu | Nghiệm thu |
|---|---|---|---|
| H01 · [TodayScreen](lib/features/learning/presentation/today_screen.dart) | QS · Quét câu nằm sâu, ví dụ lớn, mục tiêu N5 cạnh mẫu N4. | Mục tiêu cá nhân → việc đến hạn nếu có → “Quét hoặc nhập câu” → đang học hoặc khám phá → luyện tập. Khi chưa học, đưa nhập câu và kho lên trước ví dụ. | Ở 360 × 800 dp, chữ 1,0, không có cảnh báo, thấy lối nhập câu trước khi cuộn. Có bài đến hạn thì ôn đứng trước. Mục tiêu N5 và ví dụ N4 giữ đúng nhãn, không đổi mẫu. |
| H02 · [GrammarScreen](lib/features/grammar/presentation/grammar_screen.dart) | QS · Nhiều hàng chip, nhóm ngoài vùng nhìn khó tìm. | Ô tìm kiếm, lối quét và micro có nhãn, hàng cấp độ, nút “Nhóm chủ đề” kèm nhóm đã chọn và lọc đã lưu. Cho xem đầy đủ nhóm bằng điều khiển Material. | Tìm theo mẫu hoặc nghĩa, chọn cấp và nhóm cuối danh sách, lọc đã lưu, mở chi tiết rồi quay lại. Kết quả và bộ lọc như trước. Không mở cấp chưa hỗ trợ. |
| H03 · Tra cứu rỗng | QS · Chưa lưu gì và lọc không khớp dùng chung thông báo. | Nếu biết tổng đã lưu bằng 0, hướng dẫn lưu và cho bỏ lọc đã lưu. Nếu có dữ liệu nhưng tìm không khớp, cho sửa truy vấn hoặc xóa lọc. | Bỏ riêng “Chỉ mẫu đã lưu” giữ tìm kiếm và nhóm. Lỗi tải kho có thử lại, không báo kho rỗng. |
| H04 · [GrammarDetailScreen](lib/features/grammar/presentation/grammar_detail_screen.dart) | QS · Lưu nằm sâu, trạng thái học xuống hàng lệch. | Tiêu đề, cấp và bookmark → nghĩa → cấu trúc, cách dùng và ví dụ → luyện mẫu → tự đánh giá → ghi chú. Bố trí bốn mức theo 2 cột hoặc 1 cột khi thiếu chỗ. | Lưu hoặc bỏ lưu từ đầu trang cập nhật cùng một nguồn. Bỏ lưu không xóa ghi chú hay tiến độ. Đổi mức không tạo bài làm. Luyện mở đúng ID mẫu. |
| H05 · [LearningControls](lib/features/learning/presentation/learning_controls.dart) | Mã · Lỗi tải và lỗi lưu ghi chú cần phân biệt. | Giữ trình soạn theo mẫu. Hiện “Thử tải lại” khi đọc lỗi, “Thử lưu lại” khi ghi lỗi. Phản hồi cho biết nơi lưu. | Tải lại không ghi dữ liệu. Giữ nội dung khi lưu lỗi. Tạo, sửa, xóa và hủy xóa đúng ghi chú, giữ nguyên quy tắc 1–2.000 ký tự sau cắt khoảng trắng. |

### 4.3. Nhập, xác nhận và phân tích câu · B-FR-05–06, B-FR-11, M3-FR-01–04

| Mã và vị trí | Hiện trạng | Thiết kế yêu cầu | Nghiệm thu |
|---|---|---|---|
| I01 · [SentenceReviewScreen](lib/features/analysis/presentation/sentence_review_screen.dart) | QS · Micro nằm trong nhóm ảnh. Chọn ví dụ không đưa người học về ô nhập. | “Chọn cách nhập câu” gồm chụp, chọn ảnh, nói và nhập hoặc dán. Ô sửa câu là trọng tâm. Chọn ví dụ đưa ô vào vùng nhìn và thông báo đã điền. | Mỗi cách nhập đi đúng luồng. Sau chọn ví dụ sửa được câu, không tự bật bàn phím, gửi, lưu hoặc xin quyền. Từ chối quyền vẫn nhập tay được. |
| I02 · Bộ đếm và xác nhận | QS · Cùng hiện 0/1000 và 0/2000 thiếu ngữ cảnh. | Dùng một số đếm theo văn bản đã chuẩn hóa như validator. Khi có hai hành động, ghi “Trên máy tối đa 2.000 · AI tối đa 1.000 ký tự”. Chỉ có xử lý trên máy thì chỉ hiện giới hạn đó. | Với chuỗi Nhật thông thường sau trim, thử 0, 1, 1.000, 1.001, 2.000 và 2.001 ký tự. Rỗng khóa cả hai. 1.001–2.000 vẫn cho xử lý trên máy, giải thích giới hạn AI. Quá giới hạn không gửi, không tự rút câu để gửi. Giữ kiểm tra byte, Unicode và IME của từng nghiệp vụ. |
| I03 · OCR và giọng nói | Mã · Điểm nhận dạng có thể thiếu hoặc thấp. | Phân biệt văn bản nhận dạng, vùng sửa và thông tin chất lượng. Giữ nhãn mức OCR hiện có, tô vàng dòng cần kiểm tra kèm biểu tượng và chữ. Giọng nói cho rà lại bản chép. | Thử điểm cao, vừa, thấp và thiếu. Giá trị thiếu ghi “Thiết bị không cung cấp độ tin cậy”. Không bịa số hay gán điểm nhận dạng cho ngữ pháp. Ảnh lỗi, không có chữ hoặc micro lỗi đều có cách thử lại hoặc nhập tay. |
| I04 · Hạn mức và hành động Q2 | Mã · Thứ tự hiện theo cấu hình AI. | Đặt tên đích xử lý ngay trên mỗi nút. Cho biết chỉ văn bản đã xác nhận mới được gửi AI. Dùng trạng thái hạn mức thật. | Đạt từng dòng bảng Q2 bên dưới. Thử nhấn nhanh, mất mạng giữa yêu cầu, có mạng lại và sửa câu. Không phát sinh lần gửi mới do đổi giao diện. |
| I05 · [SentenceResultScreen](lib/features/analysis/presentation/sentence_result_screen.dart) | QS · Nguồn “nhập tay” cả khi chọn ví dụ. Phần trăm thiếu giải thích. | Câu gốc có cụm khớp → mẫu, cấp và nghĩa → nguồn và Q1 → xem chi tiết. Giữ lưu mẫu, lưu câu làm ghi chú và luyện mẫu ở nhóm phụ. Ẩn thời gian xử lý khỏi phần đọc chính. | Câu “日本へ行ったことがあります。” hiển thị đủ. Đánh dấu đúng đoạn do nguồn trả về, kể cả khi trước đoạn có ký tự ngoài BMP. Không có span hợp lệ thì hiển thị nguyên câu. Không suy diễn nguồn nhập. Mở đúng mẫu và quay lại còn câu. |
| I06 · Kết quả trống hoặc lỗi | Mã · Không tìm thấy mẫu là kết quả hợp lệ. | Tách “Chưa tìm thấy mẫu trong kho” với lỗi phân tích, hết lượt, phiên hết hạn và phản hồi không hợp lệ. Cho sửa câu hoặc tra cứu thủ công. | Không có mẫu vẫn đọc lại câu và mở Tra cứu được. Lỗi không tạo thẻ kết quả giả. Chỉ hiện hành động lưu hoặc luyện gắn với mẫu đã xác thực. |

**Bảng Q2 · Kiểm tra trước khi bắt đầu một yêu cầu mới**. Điều kiện văn bản hợp lệ, không bận và quyền sử dụng hiện tại vẫn áp dụng cho từng nút.

| Trạng thái có bằng chứng | Hành động chính | Hành động còn lại và phản hồi |
|---|---|---|
| Demo hoặc chỉ có xử lý cục bộ | Gợi ý ngữ pháp trên máy | Không mời gửi AI khi chưa cấu hình. Nhận diện rõ demo. |
| Kết nối, có mạng và còn lượt | Phân tích ngữ pháp AI | Gợi ý ngữ pháp trên máy là nút riêng. Chỉ gửi sau khi chọn AI. |
| Đã xác định mất mạng | Gợi ý ngữ pháp trên máy | Nút AI riêng không cho gửi mới, ghi “Cần kết nối mạng”. |
| Máy chủ xác nhận hết lượt | Gợi ý ngữ pháp trên máy | Nút AI riêng không cho gửi mới, ghi “Đã hết lượt AI”. Không đoán giờ cấp lại. |
| Chưa biết mạng hoặc hạn mức, tải lỗi, timeout | Giữ hành động theo chế độ hiện tại và điều kiện cho phép sẵn có | Gợi ý trên máy vẫn dễ thấy. Cho kiểm tra lại trạng thái khi có hỗ trợ. Không coi giá trị chưa biết là 0. |
| Đang gửi hoặc có yêu cầu cũ đang xử lý | Trong lúc gửi, khóa gửi trùng. Khi máy chủ báo đang xử lý, giữ “Kiểm tra lại kết quả AI” cho đúng yêu cầu. | Không đổi yêu cầu cũ thành lượt gửi mới. Nếu đủ điều kiện ưu tiên cục bộ, vẫn tách thao tác kiểm tra yêu cầu cũ khỏi tạo yêu cầu mới. |

Kết quả cục bộ ghi **“Gợi ý trên máy · Chưa qua AI cloud”** và áp dụng Q1 nếu có số. Kết quả AI hoặc kết hợp ghi đúng nguồn được trả về. Không lấy điểm OCR, giọng nói hoặc kết quả máy để gắn nhãn chắc chắn cho AI.

### 4.4. Luyện tập và tổng kết · B-FR-07–09, E-FR-01–04

| Mã và vị trí | Hiện trạng | Thiết kế yêu cầu | Nghiệm thu |
|---|---|---|---|
| P01 · [PracticeSetupScreen](lib/features/practice/presentation/practice_screen.dart) | QS · Nguồn khóa lấn lựa chọn dùng được. Chọn 10 nhưng phiên có 2 câu. | Nêu nguồn đã chọn, dạng bài, số tối đa và số thực có. Hiện lý do khóa. Dùng “Kho luyện tập”, “Ôn theo lịch”, “Gõ bằng bàn phím”. Đặt nút bắt đầu sau tóm tắt, trong vùng an toàn. | Với 2 câu phù hợp và giới hạn 10, ghi “Có 2 câu phù hợp · Tối đa 10” và “Bắt đầu 2 câu”. Không tự đổi lựa chọn ban đầu. Kho trống không khởi tạo phiên giả. |
| P02 · [CuratedPracticeSessionScreen · Trắc nghiệm](lib/features/practice/presentation/practice_screen.dart) | QS · Câu 1/2 nhưng thanh hoàn thành bằng 0. | Phân biệt vị trí với số đã làm. Câu Nhật chiếm chiều rộng nội dung. Toàn hàng đáp án bấm được, lựa chọn có dấu và nhãn. | Đầu phiên 2 câu đọc “Câu 1/2 · Đã làm 0”. Chưa chọn không kiểm tra được. Bỏ qua và nộp đúng hành vi cũ. Đúng hoặc sai có chữ, biểu tượng và giải thích khi có. |
| P03 · Điền từ và [_WordBankTile](lib/features/practice/presentation/practice_screen.dart) | Mã · Có chọn từ hoặc gõ. | Phân biệt từ đang dùng, chỗ trống và cách đổi phương thức. Giữ vùng sửa trên bàn phím. | Chọn, bỏ chọn và nhập bằng IME Nhật đúng cơ chế hiện có. Xác nhận chuyển đổi kana sang kanji không tự nộp. |
| P04 · Lưu bài và luyện lại | Mã · “Bấm thử lại” dễ lẫn với làm lại sau khi xem đáp án. | Khi đang lưu khóa nộp. Lỗi lưu gọi đúng thao tác hiện tại bằng “Thử lưu lại”. Sau phản hồi dùng “Làm lại câu này” kèm lời giải thích về lần đầu. | Với cùng lần nộp, thử lưu lại không tạo bản ghi thứ hai hay cập nhật lịch hai lần. Làm lại sau xem đáp án không đổi kết quả lần đầu. Nếu đường thử lại chưa bảo đảm điều này, dừng thay đổi liên quan. |
| P05 · Tổng kết phiên | Mã · Bỏ qua hết có thể hiện 0/0. | Tách đúng trên số đã trả lời lần đầu, số bỏ qua và số luyện lại. Hiện lịch tạm tính khi dữ liệu cho biết. | Hai câu, một đúng và một bỏ qua hiện 1/1 kèm 1 bỏ qua. Bỏ qua hết hiện “Bạn chưa trả lời câu nào”, không có tỷ lệ giả. |
| P06 · [PracticeSessionScreen · Phiên mẫu](lib/features/practice/presentation/practice_screen.dart) | Mã · Có luồng bài mẫu khi thiếu kho. | Dùng cùng bố cục câu hỏi. Đặt nhãn “Bài mẫu” trước khi bắt đầu và trong phiên. | Người dùng phân biệt được bài mẫu và bài từ kho, biết giới hạn ghi nhận. Không tự chuyển sang bài mẫu khi tải lỗi. |
| P07 · [WritingPracticeScreen · Dịch](lib/features/practice/presentation/writing_practice_screen.dart) | QS · Cảnh báo mất nháp ở cuối trang. | Đặt câu Việt, mục tiêu ngữ pháp, ô trả lời và “Rời màn sẽ mất bản nháp” cùng khu vực. Thu gọn gợi ý. | Thấy cảnh báo trước khi nhập. Không hứa lưu lịch sử. Khi lỗi, câu còn trong phiên theo cơ chế hiện tại. Hiện phản hồi đúng nguồn nếu có. |
| P08 · [WritingPracticeScreen · Nói](lib/features/practice/presentation/writing_practice_screen.dart) | QS · Lặp Micro và mã ngôn ngữ. | Dùng nhãn “Nói tiếng Nhật”. Phân biệt sẵn sàng, đang nghe, đã nhận câu, được sửa và lỗi quyền. Nêu rõ mục tiêu kiểm tra cấu trúc câu. | Chỉ bật micro khi người học chọn. Từ chối vẫn gõ được. Không ghi nhận đã lưu âm thanh, chấm phát âm hay lưu nhật ký khi chưa hỗ trợ. |

### 4.5. Sổ học, tiến độ và hồ sơ · B-FR-03–04, B-FR-09, B-FR-12–13, M3-FR-05–06

| Mã và vị trí | Hiện trạng | Thiết kế yêu cầu | Nghiệm thu |
|---|---|---|---|
| L01 · [NotebookScreen](lib/features/learning/presentation/notebook_screen.dart) | QS · Đếm lặp và hai trạng thái trống không đồng đều. | Tách Mẫu và Ghi chú thành hai mục chính, chỉ đếm một lần trên mỗi mục. Bộ lọc phụ nằm dưới. Khi trống có “Đến kho ngữ pháp” hoặc “Chọn mẫu để ghi chú”. | Hai lối vào mở đúng kho. Khi lọc không khớp có cách bỏ lọc. Ghi chú mở đúng mẫu, thiếu dữ liệu mẫu vẫn báo ghi chú còn trên máy nếu đã xác nhận. |
| L02 · [NotebookNote và _ConflictResolutionCard](lib/features/learning/presentation/notebook_screen.dart) | Mã · Hai phiên bản có thể khác nhau. | Gắn nhãn bản trên máy và bản máy chủ, hiển thị đủ nội dung, hai lựa chọn rõ hậu quả. Không dùng màu làm dấu phân biệt duy nhất. | Dùng dữ liệu thử cô lập. Đọc được hai bản dài. Không tự chọn khi mở hoặc đóng. Khi đang xử lý không gửi hai lần. Lỗi vẫn có đường xem lại. |
| L03 · [ProgressScreen](lib/features/learning/presentation/progress_screen.dart) | QS · Tiêu đề N5 nhưng đếm cả N4. Cảnh báo đỏ khi chưa làm. | Tách mục tiêu cá nhân khỏi “Mức ghi nhớ toàn bộ kho”. Bốn trạng thái có nhãn, số và chỉ báo chọn. Cảnh báo chỉ dùng khi có lỗi cần xem. | Với dữ liệu thử 45 N5 và 45 N4, tổng 90 mang nhãn toàn kho. Mở Mới có thể thấy N4. Phân biệt chưa làm, đã làm không sai và có lỗi. Chữ “Đang học” đạt C5 ở theme tối. |
| L04 · [PracticeHistoryScreen · Lịch sử](lib/features/practice/presentation/practice_history_screen.dart) | QS · Lọc Nói khi chưa có bài lại mời làm bài để tạo lịch sử. | Ưu tiên thông báo dạng bài chưa hỗ trợ nhật ký, sau đó mới xét lịch sử rỗng hoặc bộ lọc rỗng. Dữ liệu minh họa phải có nhãn riêng. | Thử Dịch và Nói với 0 và nhiều bài trắc nghiệm. Không hứa lưu nhật ký chưa hỗ trợ. Minh họa không làm tăng số lượt. |
| L05 · [PracticeHistoryScreen · Sổ lỗi](lib/features/practice/presentation/practice_history_screen.dart) | QS · Nhiều chỉ số 0. | Một thông báo trung tính nếu chưa làm. Khi có bài và không sai, ghi rõ chưa có lỗi cần ôn. Có lỗi mới hiển thị nhóm ưu tiên. | Chạy ba tập dữ liệu tương ứng. Trạng thái tải hoặc lỗi truy vấn không hiện thông điệp “không có lỗi”. |
| L06 · [ProfileScreen](lib/features/learning/presentation/profile_screen.dart) | QS · Quy tắc phút học và phạm vi nút lưu khó hiểu. | Tách hồ sơ học tập, giao diện, đồng bộ và tài khoản. Ví dụ mục tiêu, giới hạn phút trong trợ giúp. “Lưu hồ sơ” gắn với form. Ghi “Áp dụng ngay” cạnh lựa chọn theme. | Thử 0, 1, 1.440 và 1.441 phút. Giữ validation. Chuyển Hệ thống, Sáng, Tối không tự lưu form. Đăng xuất bận hoặc lỗi có phản hồi riêng. |
| L07 · [SyncBanner](lib/features/learning/presentation/sync_banner.dart), Sổ học và Hồ sơ | Mã · Nhãn “Sổ tay” khác tên tab. [pendingSyncProvider](lib/app/providers.dart) loại bản xung đột. | Thống nhất “Sổ học”. Cùng trạng thái phải có cùng nghĩa trên ba vùng. Nút thử đồng bộ ghi đúng hành động, không mô tả là mở xung đột. | Đạt bảng đồng bộ ở mục 5. Với 0 mục chờ và 1 xung đột, vẫn thấy xung đột, không khẳng định đã sao lưu. |

## 5. Trạng thái dùng chung

Áp dụng theo từng nguồn dữ liệu độc lập. Ví dụ, khi đã tải kho nhưng lịch sử đang lỗi, người học vẫn đọc được mẫu và biết riêng phần lịch sử chưa thể hiển thị.

| Mã | Trạng thái | Hành vi và cách kiểm tra |
|---|---|---|
| S1 | Tải lần đầu và làm mới | Làm chậm phản hồi. Dùng `SkeletonBox` theo vùng hoặc chỉ báo có nhãn. Khi có dữ liệu đệm hợp lệ của đúng người dùng, giữ nội dung và báo đang cập nhật. Không chớp thông báo trống hay số 0. |
| S2 | Rỗng | Chỉ kết luận sau khi đọc thành công. Tách chưa từng có dữ liệu, không khớp bộ lọc, không có việc đến hạn và tính năng chưa hỗ trợ. Mỗi trường hợp có lời giải thích và bước tiếp theo phù hợp. |
| S3 | Lỗi và thử lại | Mô phỏng lỗi đọc, ghi và mạng. Nêu việc chưa thành công, dữ liệu còn ở đâu nếu biết và đúng thao tác phục hồi. Không xóa nội dung nhập trong phiên, lộ stack trace hay tự nộp lại. |
| S4 | Thành công | Chỉ báo thành công sau phản hồi tương ứng. Cập nhật trạng thái tại chỗ, thông báo ngắn qua ngữ nghĩa trợ năng. Thông tin cần xử lý tiếp không chỉ nằm trong thông báo tự biến mất. |
| S5 | Bận, khóa và quyền | Thử chạm hai lần, quay lại, hủy chọn ảnh, từ chối quyền camera hoặc micro. Chỉ xin quyền sau hành động chủ động. Nêu lý do khóa, cho cách tiếp tục khi có. Không bắt buộc cấp quyền để nhập tay. |
| S6 | Demo, preview, connected | Dùng nhãn rõ ràng trong môi trường mô phỏng. Không tuyên bố đã gửi email, gọi AI, đồng bộ máy chủ hoặc lưu hồ sơ thật dựa trên dữ liệu demo. Connected vẫn có thể hoạt động cục bộ khi ngoại tuyến. |

**L07 · Bảng trạng thái lưu và đồng bộ**

| Điều kiện | Nội dung cần thấy | Tiêu chí kiểm tra |
|---|---|---|
| Ghi cục bộ thành công | Đã lưu trên thiết bị | Không ngụ ý đã tải lên máy chủ. Demo chỉ hiển thị mức cục bộ. |
| Có mục chờ | Đang chờ đồng bộ (n), hoặc Chờ mạng (n) khi biết mất mạng | Số đếm đúng nguồn. Không gọi là “Đang đồng bộ” nếu worker chưa chạy. |
| Đang chạy | Đang đồng bộ… | Không bấm chạy trùng. Không làm biến mất thông tin xung đột chưa giải quyết. |
| Có xác nhận thành công | Đã đồng bộ | Chỉ báo khi có bằng chứng thành công đúng phạm vi và không còn lỗi, mục chờ hoặc xung đột liên quan. Khi chỉ biết số chờ bằng 0, ghi “Không có mục chờ” hoặc ẩn banner. |
| Thất bại hoặc chưa đọc được trạng thái | Chưa đồng bộ được hoặc Chưa đọc được trạng thái | Tách lỗi truyền dữ liệu khỏi lỗi đọc hàng đợi. Cho thử lại đúng thao tác, không ghi đè bản cục bộ. |
| Có xung đột | Có n xung đột ghi chú trong Sổ học | Giữ thông báo đến khi có kết quả giải quyết. Nếu đồng thời lỗi mạng, vẫn tìm thấy cảnh báo xung đột trong Sổ học. |

## 6. Responsive và khả năng tiếp cận

| Mã | Yêu cầu | Tiêu chí nghiệm thu |
|---|---|---|
| R1 | Bố cục thích ứng theo chiều rộng có sẵn. Giữ cột đọc căn giữa tối đa 640 dp như `AppShell`. | Thử 320 × 640, 360 × 800, 800 × 360 và 1024 × 768 dp. Không tràn, cắt nội dung, cuộn ngang toàn trang hoặc che nút cuối. Cho phép cuộn dọc khi phóng chữ. |
| R2 | Tôn trọng phóng chữ, SafeArea, thanh hệ thống và bàn phím Nhật. | Thử hệ số 1,0, 1,4 và 2,0. Nhãn dài xuống dòng, hàng chuyển thành cột khi cần. Khi bàn phím mở, cuộn được đến ô đang sửa, lỗi và nút tiếp tục. Không vô hiệu hóa phóng chữ. |
| R3 | Mỗi vùng chạm ít nhất 48 × 48 dp, kể cả lưu, micro, xóa và hiện mật khẩu. | Kiểm tra kích thước vùng thực nhận chạm. Các vùng không chồng lấn. Có tooltip và tên trợ năng mô tả hành động, ví dụ “Bỏ lưu mẫu 〜たことがある”. |
| R4 | TalkBack đọc theo trình tự tiêu đề → nội dung → hành động. Cung cấp nhãn, vai trò, giá trị và trạng thái bằng `Semantics` khi widget mặc định chưa đủ. | Duyệt bằng TalkBack qua tab, bộ lọc, đáp án, thanh tiến độ, trạng thái khóa và lỗi. Không đọc lặp icon trang trí. Sau đóng hộp thoại, tiêu điểm về đúng thao tác gọi. |
| R5 | Thông tin không phụ thuộc màu, cử chỉ hoặc chuyển động. Hỗ trợ hệ thống, sáng và tối. | Kiểm tra C5 ở cả hai theme, nhìn đơn sắc vẫn phân biệt đúng/sai, đã chọn và cần ôn. Khi hệ thống giảm chuyển động, không cần đợi hiệu ứng để đọc hoặc thao tác. |
| R6 | Bảo toàn chữ Nhật và vùng đánh dấu. | Thử câu ngắn, nhiều dòng, chuỗi dài, ký tự ghép và emoji. Không cắt chữ bằng dấu ba chấm ở câu cần đọc. Không chèn xuống dòng thủ công làm lệch vị trí, bản sao chép hay văn bản gửi đi. |

## 7. Tái sử dụng, ràng buộc kỹ thuật và nghiệm thu

### 7.1. Thành phần cần giữ

| Vị trí | Giữ nguyên hoặc tái sử dụng | Cách kiểm tra |
|---|---|---|
| [AppShell](lib/app/app_shell.dart), [BunlyApp](lib/app/bunly_app.dart), [thương hiệu](lib/app/bunly_brand.dart) | Logo, cổng phiên, `NavigationBar`, `IndexedStack`, controller cuộn, cơ chế Back và liên kết sâu. | A01–A02 và luồng đăng nhập, đổi tài khoản, phục hồi phiên. |
| [Theme](lib/app/bunly_theme.dart), [ThemeController](lib/features/settings/presentation/theme_controller.dart) | Material 3, `ColorScheme`, `BunlyTones`, `TextTheme` và theme của nút, chip, thanh điều hướng. Đặt màu theo vai trò ở theme, tránh rải mã hex theo màn. | C1–C5, D1–D3, R5 và đổi theme tại L06. |
| [Widget học tập](lib/features/learning/presentation/learning_widgets.dart) | `LearningPage`, `LearningListPage`, `LearningSection`, `PageHeading`, `GrammarEntry`, `GrammarExamplePanel`, `LearningStatusBadge`, `StackedProgressBar`, `SkeletonBox`, `LearningNotice`, `LearningError`. | Cùng một mẫu có nghĩa, cấp, trạng thái và bookmark nhất quán ở H01–H04, L01–L03. |
| [Điều khiển học tập](lib/features/learning/presentation/learning_controls.dart), [Sổ học](lib/features/learning/presentation/notebook_screen.dart), [SyncBanner](lib/features/learning/presentation/sync_banner.dart) | Dùng lại callback lưu, ghi chú, xóa, xử lý xung đột, listener và vòng đời đồng bộ. | H04–H05, L01–L02, L07. Một lần xác nhận chỉ tạo một thao tác. |
| [Xác nhận câu](lib/features/analysis/presentation/sentence_review_screen.dart), [kết quả](lib/features/analysis/presentation/sentence_result_screen.dart) | Giữ bộ điều khiển nháp, phiên yêu cầu, `_OcrDiagnosticsBar`, `_SpeechDiagnosticsBar`, `_QuotaBanner`, `SelectableText.rich` và `_buildHighlightedTextSpans`. | I01–I06, Q1–Q2. So sánh ID mẫu, văn bản đã xác nhận và vị trí UTF-16 trước và sau. |
| [Luyện tập](lib/features/practice/presentation/practice_screen.dart), [viết và nói](lib/features/practice/presentation/writing_practice_screen.dart) | Dùng lại `_SelectableSourceTile`, `_PracticeModeTile`, `_FormattedPromptText`, `_WordBankTile` và `_VoiceRecorderCard` trong đúng thư viện. Giữ state phiên và cơ chế nộp bài. | P01–P08, đối chiếu kết quả và số lần ghi với cùng bộ dữ liệu. |

### 7.2. Ràng buộc khi triển khai sau này

- **T1 · Kiến trúc.** Giữ Flutter theo [.flutter-version](.flutter-version), thư viện trong [pubspec.yaml](pubspec.yaml), Riverpod và chiều phụ thuộc presentation → domain ← data. UI dùng controller, provider và use case hiện có. Không gọi trực tiếp Drift, Supabase hoặc SDK từ widget mới. Không chuyển logic nghiệp vụ vào theme.
- **T2 · Toàn vẹn dữ liệu.** Giữ khóa widget phục vụ test, ID mẫu, request ID, attempt ID, namespace, phân tách user, trạng thái lưu độc lập với tự đánh giá, tính điểm và lịch ôn. Giữ validator [AI](lib/features/analysis/domain/grammar_analysis.dart) và [trên máy](lib/features/analysis/domain/sentence_preview.dart). Không đổi schema, outbox, RLS hoặc hợp đồng API để khớp bố cục.
- **T3 · Quyền riêng tư.** Không tự gửi ảnh, âm thanh hoặc câu nháp. Không ghi token, câu riêng tư hay thông tin tài khoản vào ảnh minh chứng và log. Thay đổi UI không cấp quyền thao tác trên Supabase hosted.
- **T4 · Phạm vi review.** Đối chiếu diff với T1–T3. Nếu một tiêu chí cần thay đổi ngoài presentation hoặc theme, ghi phụ thuộc, tách phần việc và xin xác nhận trước. Giữ mọi chức năng chưa kiểm chứng ở trạng thái tương ứng.

### 7.3. Ma trận kiểm chứng sau khi có bản triển khai

| Nhóm | Kiểm thử hiện có cần rà soát và bổ sung khi thiếu | Kịch bản thủ công |
|---|---|---|
| A01–A07, L06 | [app_shell_test](test/presentation/app_shell_test.dart), [auth_ux_and_settings_test](test/presentation/auth_ux_and_settings_test.dart), [sign_out_controller_test](test/presentation/sign_out_controller_test.dart) | Khôi phục phiên, preview, tài khoản A → đăng xuất → B, quay lại và đổi theme. |
| H01–H05, L01–L03, L07 | [personal_test](test/presentation/personal_test.dart), [grammar_boundary_test](test/presentation/grammar_boundary_test.dart) | Tra cứu → lưu → ghi chú → mở lại ngoại tuyến → kết nối lại. Kiểm tra xung đột bằng hồ sơ thử cô lập. |
| I01–I06, Q1–Q2 | [sentence_flow_test](test/presentation/sentence_flow_test.dart), [ocr_ai_practice_flow_test](test/presentation/ocr_ai_practice_flow_test.dart) | Nhập hoặc OCR → chỉnh sửa → xác nhận → kết quả → chi tiết. Thử hết lượt, mất mạng, timeout và kiểm tra lại cùng yêu cầu. |
| P01–P08, L04–L05 | [practice_flow_test](test/presentation/practice_flow_test.dart) | Bỏ qua, đúng, sai, thử lưu, luyện lại, tổng kết, lịch sử và sổ lỗi. Kiểm tra Dịch và Nói riêng. |
| C1–C5, D1–D3, S1–S6, R1–R6 | [stitch_ui_test](test/presentation/stitch_ui_test.dart), [app_test](test/presentation/app_test.dart) | So sánh ảnh sáng và tối, màn hẹp, chữ lớn, xoay ngang, bàn phím Nhật và TalkBack trên Android thật. |

**Điều kiện đóng một thay đổi**

1. Đối chiếu hàng nghiệm thu tương ứng, trạng thái liên quan và T1–T4. Ghi mã, SHA bản triển khai, thiết bị, mode, theme, tỷ lệ chữ, bước thử, kỳ vọng, thực tế, bằng chứng và kết luận đạt, chưa đạt, bị chặn hoặc chưa thử.
2. Chạy kiểm tra định dạng Dart, `flutter analyze`, các test liên quan và `flutter test` theo [hướng dẫn phát triển](documents/development/GETTING_STARTED.md) khi có thay đổi Flutter. Không coi tên test trong bảng là bằng chứng đã có đủ độ phủ.
3. Xác minh trực quan trên Android thật theo INF-17 và UAT tương ứng của PRD. Tách kết quả demo, dữ liệu giả lập, connected và dịch vụ thật. Chỉ ghi nhận hiệu năng sau khi đo trên bản profile hoặc release.
4. Không đánh dấu đạt nếu mất dữ liệu, gửi trùng, gắn nhầm người dùng, sai nhãn nguồn, thay đổi kết quả học hoặc còn lỗi ngăn hoàn thành luồng. Các mục phụ thuộc dịch vụ chưa kiểm chứng tiếp tục ghi rõ giới hạn.

**Trạng thái phát hành tài liệu** · Đã đặc tả yêu cầu và ghi nhận xác nhận Q1–Q2. Chưa thực hiện thay đổi ứng dụng hoặc nghiệm thu UI theo đặc tả này.
