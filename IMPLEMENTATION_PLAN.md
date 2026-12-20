# Bunly · Kế hoạch triển khai UI/UX Minimal Learning

**Trạng thái — chỉ lập kế hoạch.** Chưa triển khai Flutter, chưa chạy nghiệm thu và chưa có giai đoạn nào được phép tự động bắt đầu. Mỗi lần chỉ thực hiện phần người dùng chỉ định, báo cáo rồi dừng. Thứ tự dưới đây thể hiện quan hệ phụ thuộc và mức ưu tiên.

| Mốc lập kế hoạch | Kết quả đối chiếu |
|---|---|
| Git | Nhánh `dev`, HEAD `d232693`. Trước khi tạo kế hoạch, không có diff ở file được theo dõi hoặc staged. Có sẵn `?? UI_UX_CHANGE_SPEC.md`, phải giữ nguyên. |
| Đặc tả | [UI_UX_CHANGE_SPEC.md](UI_UX_CHANGE_SPEC.md) v1.0, 33 mã màn hình và thay đổi. Mục 3 là hệ thống thiết kế đã chọn. Q1 giữ độ khớp, Q2 tách hai hành động. Phần khóa nút và nhận biết mất mạng được người dùng tách ra để duyệt riêng. |
| Nền tảng | Flutter 3.35.7 theo [.flutter-version](.flutter-version), Dart, Material 3. Chỉnh widget, thuộc tính trình bày và theme. Repo hiện có nền Android và iOS, chưa có thư mục đích desktop hay web. |
| Tài liệu chưa có | Không tìm thấy file riêng mang tên `PROJECT_ANALYSIS.md`, `UI_UX_AUDIT.md`, `DESIGN_SYSTEM.md` hoặc kế hoạch cũ. Dùng nội dung phân tích và audit trong cuộc trao đổi, đặc tả và mã hiện tại. Không tạo lại các tài liệu thiếu. |

## 1. Quy tắc triển khai

1. **Chốt phạm vi trước từng phần.** Xem lại nhánh, SHA, trạng thái và diff. Liệt kê đúng mã đặc tả, file, widget và test liên quan. Danh sách dưới đây là file dự kiến, không phải lệnh sửa tất cả. Nếu theme đã đáp ứng một màn, chỉ kiểm tra màn đó.
2. **Chỉ sửa giao diện.** Giữ nguyên constructor, kiểu dữ liệu, props, key, callback, event handler, điều kiện bật/tắt, route, thứ tự nghiệp vụ và state. Có thể thay bố cục, cách xuống dòng, màu, nhãn, thông tin trợ năng hoặc cách trình bày giá trị đã được màn nhận. Di chuyển điều khiển phải giữ nguyên hành động, danh tính và ngữ cảnh của nó.
3. **Không mở rộng phạm vi.** Không sửa provider, controller, use case, domain, data, API, xác thực, cơ sở dữ liệu, worker, dependency, lockfile, cấu trúc thư mục hoặc PRD. Không lấy dữ liệu minh họa thay API. Không xóa chức năng, tạo worktree, commit, push hay merge.
4. **Giới hạn từng lượt.** Nếu chỉ được giao một màn, không đổi theme toàn cục hoặc widget dùng chung ngoài phạm vi. Ghi phụ thuộc và xin xác nhận trước. Khi gặp thay đổi của người khác ở cùng vùng code, không ghi đè, không reset và không tự khôi phục file.
5. **Kiểm tra rồi báo cáo.** Sau từng component hoặc màn, đọc diff theo đường dẫn, chạy kiểm tra liên quan và đối chiếu giao diện. Nếu có phần cần đổi hành vi, dừng phần đó, ghi mã phụ thuộc tại mục 4 và xin xác nhận trước khi làm. Không đánh dấu đạt toàn bộ mã nếu còn tiêu chí bị chặn.

## 2. Thứ tự đề xuất

| Giai đoạn | Phạm vi chính | Điều kiện bắt đầu | Rủi ro chính |
|---|---|---|---|
| 0 | Ghi nhận hiện trạng | Có chỉ định kiểm tra | Không phân biệt lỗi cũ với hồi quy |
| 1 | C1–C5, D1–D3 · Theme | Có mốc so sánh | Ảnh hưởng đồng loạt nhiều màn |
| 2 | A01–A02 · Widget dùng chung và khung ứng dụng | Sau 1 | Mất vị trí cuộn, nhãn và tiêu điểm |
| 3 | H01–H05 · Hôm nay, Tra cứu, Chi tiết | Sau 2 | Lẫn lưu mẫu với thay đổi trạng thái học |
| 4 | I01–I06, Q1–Q2 · Nhập và phân tích câu | Sau 3 | Đổi đích xử lý hoặc gửi câu ngoài ý muốn |
| 5 | P01–P08 · Luyện tập | Sau 3, kiểm tra liên màn với 4 | Nộp trùng, sai kết quả hoặc lịch ôn |
| 6 | L01–L05, L07 · Sổ học, tiến độ, lịch sử và đồng bộ | Sau 3 và 5 | Thông báo sai về dữ liệu và đồng bộ |
| 7 | A03–A07, L06 · Tài khoản, hồ sơ và theme | Sau 2, đối chiếu L07 với 6 | Sai nhãn preview, ảnh hưởng khôi phục phiên |
| 8 | S1–S6, R1–R6, T1–T4 · Kiểm tra xuyên suốt | Sau các phần được giao | Bỏ sót kích thước, mode hoặc trạng thái |

Áp dụng S1–S6, R1–R6 và T1–T4 ngay tại từng giai đoạn. Giai đoạn 8 tổng hợp bằng chứng, không dồn việc kiểm tra giao diện đến cuối. Có thể giao riêng từng phần nếu các điều kiện liên quan đã được kiểm chứng.

## 3. Công việc và tiêu chí nghiệm thu từng giai đoạn

Các liên kết trong cột file trỏ đến mã nguồn hiện có. Test nêu dưới mỗi giai đoạn là test cần **chạy và đối chiếu**, không mặc định được sửa. Danh mục đầy đủ ở mục 5.

### Giai đoạn 0 · Ghi nhận hiện trạng

**File sửa:** Không có. Đọc [AppShell](lib/app/app_shell.dart), [theme](lib/app/bunly_theme.dart), [widget chung](lib/features/learning/presentation/learning_widgets.dart), màn được giao và test tương ứng. Đối chiếu [Figma Bunly](https://www.figma.com/design/39hHCJ2CmxZNbe5NAUd6sA/Bunly?node-id=0-1) theo khung liên quan. Dùng màu của đặc tả, số liệu từ ứng dụng.

- Ghi lại SHA, file thay đổi sẵn, SDK, thiết bị, mode, theme, tỷ lệ chữ và kiểm tra trước sửa. Lấy ảnh mốc của luồng được giao ở cùng dữ liệu và kích thước sẽ dùng sau sửa. Không chụp thông tin cá nhân hoặc token.
- Lập danh sách key, callback, trạng thái hiển thị và đường quay lại phải bảo toàn. Đọc các test so khớp chuỗi trước khi thay nhãn. Ví dụ `app_shell_test.dart` tìm “Mẫu đã lưu (1)” và `ocr_ai_practice_flow_test.dart` tìm “1 mẫu đến hạn ôn (SRS)”.
- **Nghiệm thu:** Có mốc so sánh hoặc ghi rõ phần không thể đo, danh sách file và mã được giao, kết quả kiểm tra trước sửa, lỗi cũ và các điểm cần duyệt riêng. Không lấy kết quả test lịch sử làm kết quả cho checkout hiện tại.

### Giai đoạn 1 · Bảng màu, typography và kích thước

| File dự kiến | Tái sử dụng và thay đổi tối thiểu |
|---|---|
| [lib/app/bunly_theme.dart](lib/app/bunly_theme.dart) | Giữ `bunlyTheme`, `BunlyTones`, `ColorScheme`, `TextTheme`, theme của nút, chip, card và thanh điều hướng. Chỉ đổi thuộc tính hiện có. Không thêm tham số vào theme extension. |

**Thứ tự:** màu sáng và tối → chữ Việt, Nhật → nút, chip và vùng chạm. Kiểm tra tác động từng nhóm trước khi đi tiếp.

- **C1–C4:** nền sáng `#FFF7DD`, cụm khớp và mục chọn `#B4DEBD`, bộ lọc và thông tin hỗ trợ `#91C4C3`, nút chính `#80A1BA`. Chữ và icon trên bốn nền đặc dùng `#111E16`. Nút xanh lam có đường viền tối trên nền kem. Giữ nền tối và màu lỗi theo đặc tả.
- **C5, D1–D3:** đo trên màu hiển thị thực, chữ tối thiểu 4,5∶1, đường biên cần thiết, icon và dấu tiêu điểm tối thiểu 3∶1. Chữ thân bài 16 sp, câu Nhật 20–22 sp, mẫu 24–28 sp. Lề điện thoại 16 dp, đệm nhóm 16, khoảng cách 8–12 và 24 dp. Nút chính cao tối thiểu 52 dp và cho phép giãn.
- **Rủi ro:** thay trực tiếp `primary` có thể làm chữ hoặc icon dùng chung thiếu tương phản. Kiểm tra riêng nút, văn bản, trạng thái chọn, nhấn, khóa và Dark Mode. Không đổi font đóng gói hay thay logo.
- **Nghiệm thu:** ảnh đối chiếu sáng và tối của Hôm nay, Chi tiết, Tiến độ, một form xác thực và một câu luyện. Không mất ký tự Nhật, dấu tiếng Việt hoặc tín hiệu lỗi. Chạy K1, K2, K3 và K6.

### Giai đoạn 2 · Widget chung, khởi động và điều hướng

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| D1–D3 · [learning_widgets.dart](lib/features/learning/presentation/learning_widgets.dart) | Chỉnh từng nhóm `LearningPage`, `LearningListPage`, `PageHeading`, `LearningSection`, rồi `GrammarEntry`, `GrammarExamplePanel`, `LearningStatusBadge`, `StackedProgressBar`, `SkeletonBox`, `LearningNotice`, `LearningError`. | Giảm thẻ lồng nhau, cùng mẫu hiện cùng cấp và trạng thái ở các nơi sử dụng. Thanh tiến độ có mô tả đọc được. Không đổi dữ liệu, hàm tính hoặc constructor. |
| A01 · [bunly_app.dart](lib/app/bunly_app.dart) | Chỉ trình bày `_SessionLoadingScreen`, `_SlowRestoreCard`, `_SessionErrorScreen`. | Xem tải nhanh, chờ lâu, lỗi rồi phục hồi. Không đổi thời gian chờ, nhánh xác thực hoặc hiển thị thoáng qua dữ liệu tài khoản cũ. |
| A02 · [app_shell.dart](lib/app/app_shell.dart) | Giữ `AppShell`, `BunlyLogoMark`, `NavigationBar`, `IndexedStack`, `PopScope` và controller cuộn. Chỉ chỉnh nhãn, vùng chạm và trình bày. | Bốn tab đúng thứ tự. Đổi tab còn truy vấn và cuộn, chọn lại về đầu, Back từ chi tiết đúng ngữ cảnh, hồ sơ mở như cũ. |

**Rủi ro và kiểm tra:** thay thứ tự widget có thể mất state hoặc focus. Kiểm tra key, vị trí cuộn và tương tác trước/sau bằng K1, K2, K3. Không sửa [bunly_brand.dart](lib/app/bunly_brand.dart) chỉ để đổi khoảng đệm trên màn.

### Giai đoạn 3 · Luồng Hôm nay → Tra cứu → Chi tiết

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| H01 · [today_screen.dart](lib/features/learning/presentation/today_screen.dart) | Dùng `TodayScreen`, `LearningSection`, `GrammarEntry`, `GrammarExamplePanel`. Rút gọn phần giới thiệu, đưa nút nhập câu hiện có lên trước ví dụ. | 360 × 800 dp, chữ 1,0, không có cảnh báo, thấy lối nhập câu ngay và mở bằng một chạm. Bài đến hạn vẫn ưu tiên. Mục tiêu N5 không gắn sai nhãn cho mẫu N4. |
| H02–H03 · [grammar_screen.dart](lib/features/grammar/presentation/grammar_screen.dart) | Giữ ô tìm, chip cấp, nhóm, lọc đã lưu và `_GrammarListSkeleton`. Làm rõ các nhóm có thể cuộn, phân biệt rỗng dựa trên dữ liệu đã tải. | Tìm theo mẫu hoặc nghĩa, chọn nhóm cuối, bật/tắt đã lưu rồi quay lại từ chi tiết. Bộ lọc khác còn nguyên. Cache, lỗi và chưa lưu mẫu nào hiển thị khác nhau. |
| H04 · [grammar_detail_screen.dart](lib/features/grammar/presentation/grammar_detail_screen.dart) và [learning_controls.dart](lib/features/learning/presentation/learning_controls.dart) | Tăng diện tích đọc câu, tổ chức nghĩa, cấu trúc, ví dụ và luyện mẫu. Dùng `LearningControls`, `_StatusChoicePill` với bố cục 2 cột hoặc 1 cột. | Bốn trạng thái đủ chữ. Luyện mở đúng ID. Lưu hoặc bỏ lưu không đổi ghi chú và tiến độ. Đổi tự đánh giá không sinh bài làm. |
| H05 · [grammar_detail_screen.dart](lib/features/grammar/presentation/grammar_detail_screen.dart) | Form ghi chú thực tế nằm ở đây. Giữ trường nhập, nút lưu, sửa, xóa, hủy và hộp thoại hiện tại. Làm rõ lỗi đọc so với lỗi ghi. | Kiểm tra thêm, sửa, hủy, xóa, lỗi lưu và giới hạn hiện có. Giữ nội dung nhập khi lỗi. Không sinh thao tác ghi khi chỉ đọc. |

**Rủi ro và kiểm tra:** không tách bookmark khỏi callback nội bộ bằng cách sao chép logic. Không thêm đường điều hướng, chọn lại mẫu hay tạo bộ lọc mới. Chạy K1, K3, K4 và K5. Xem giới hạn X2–X3 ở mục 4.

### Giai đoạn 4 · Nhập câu, OCR và kết quả

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| I01–I03 · [sentence_review_screen.dart](lib/features/analysis/presentation/sentence_review_screen.dart) | Dùng `SentenceReviewScreen`, `_OcrDiagnosticsBar`, `_SpeechDiagnosticsBar`. Nhóm theo cách nhập, ưu tiên vùng sửa, diễn giải hai giới hạn theo đích. Chỉ dọn bộ đếm trùng ở lớp hiển thị. | Xem rỗng, 1, 1.000, 1.001, 2.000, 2.001 ký tự, văn bản có xuống dòng và IME Nhật. Đếm khớp cách chuẩn hóa hiện có. Không đổi `maxLength`, bộ lọc nhập hoặc validator. OCR thấp có nhãn, thiếu điểm không gán 0. Thử hủy và từ chối quyền. |
| I04, Q2 · [sentence_review_screen.dart](lib/features/analysis/presentation/sentence_review_screen.dart) | Giữ `_QuotaBanner`, nút AI và nút trên máy. Khi dữ liệu hạn mức đã có xác nhận hết lượt, ưu tiên thị giác cho nút trên máy, di chuyển cả nút cùng key và callback nếu cần. | Demo chỉ có hành động cục bộ. Còn lượt thấy hai lựa chọn đúng đích. Đang tải, timeout hoặc thiếu quyền không suy ra hết lượt. Giữ đường kiểm tra yêu cầu cũ với cùng ID. Phần khóa nút và mất mạng thuộc X1. |
| I05–I06, Q1 · [sentence_result_screen.dart](lib/features/analysis/presentation/sentence_result_screen.dart) | Giữ `SelectableText.rich`, `_buildHighlightedTextSpans`, thẻ kết quả và hành động lưu, luyện. Đặt câu gốc trước nghĩa, ghi “Độ khớp trên máy · 98%” khi nguồn trả 98% và giải thích theo đặc tả. | Không bịa phần trăm, không gắn điểm OCR cho AI. Thử ký tự ngoài BMP trước cụm khớp, thiếu span, không khớp và lỗi. Sao chép được nguyên câu. Vào chi tiết, Back và lưu ghi chú vẫn đúng mẫu. |

**Rủi ro và kiểm tra:** nút nổi bật sai đích có thể gửi nháp lên AI. Đối chiếu key, callback, văn bản gửi và request ID, không gán lại hành động theo nhãn. Chạy K4, K5 và kiểm tra từng dòng bảng Q2 trong đặc tả. Không đánh dấu đạt toàn bộ Q2 khi X1 còn mở.

### Giai đoạn 5 · Luyện tập

Chia thành ba lượt review độc lập. File [practice_screen.dart](lib/features/practice/presentation/practice_screen.dart) chứa cả widget và logic điều phối. Chỉ sửa cây hiển thị của phần được giao.

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| P01 · [practice_screen.dart](lib/features/practice/presentation/practice_screen.dart) | `PracticeSetupScreen`, `_SelectableSourceTile`, `_LockedSourceRow`, `_PracticeModeTile`. Làm rõ nguồn chọn, lý do khóa, số câu có thể làm và nút bắt đầu. | Có 2 câu phù hợp, giới hạn 10 thì hiện cả hai số và nút bắt đầu 2 câu. Không tự đổi nguồn, mở khóa hoặc tạo phiên khi kho rỗng. |
| P02–P06 · [practice_screen.dart](lib/features/practice/presentation/practice_screen.dart) | `CuratedPracticeSessionScreen`, `_FormattedPromptText`, `_WordBankTile`, `PracticeSessionScreen`. Tách vị trí câu, số đã làm, phản hồi và tổng kết. Phân biệt phiên mẫu. | Đầu phiên 2 câu hiện 1/2 và đã làm 0. Đáp án có nhãn chọn, IME không tự nộp. Một đúng, một bỏ qua hiện 1/1 và bỏ qua 1. Bỏ qua hết không hiện 0/0. Luyện lại không thay lần đầu. Phiên mẫu nêu giới hạn lưu. |
| P07–P08 · [writing_practice_screen.dart](lib/features/practice/presentation/writing_practice_screen.dart) | `WritingPracticeScreen`, `_TranslationContextCard`, `_VoiceContextCard`, `_VoiceRecorderCard`. Đưa cảnh báo mất nháp cạnh ô nhập. Gọn hướng dẫn, rõ trạng thái nghe và sửa. | Thấy giới hạn lưu trước khi nhập, từ chối micro vẫn gõ được, phản hồi ghi đúng nguồn. Không hứa chấm phát âm hoặc lưu lịch sử chưa được hỗ trợ. |

**Rủi ro và kiểm tra:** phân biệt thử lưu với làm lại sau khi xem đáp án, kể cả khi thao tác lỗi là bỏ qua. Không sửa `_pendingAttemptId`, hàm nộp, chấm, lịch ôn hoặc trạng thái bàn phím. Chạy K5, K6, đối chiếu số lượt thực tế trước và sau, xem X4.

### Giai đoạn 6 · Sổ học, thống kê và trạng thái đồng bộ

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| L01–L02 · [notebook_screen.dart](lib/features/learning/presentation/notebook_screen.dart) | `NotebookScreen`, `NotebookNote`, `_ConflictResolutionCard`. Phân biệt mục chính và bộ lọc, giảm số đếm lặp. Đặt hai phiên bản ghi chú cạnh nhãn nguồn tương ứng. | Mẫu và ghi chú có nội dung rỗng phù hợp. Hai bản dài đọc đủ. Không tự chọn bản khi mở, đóng hoặc lỗi. Kiểm tra bằng môi trường thử cô lập, không kích hoạt mô phỏng trên ghi chú thật. |
| L03 · [progress_screen.dart](lib/features/learning/presentation/progress_screen.dart) | `ProgressScreen`, `_StatusTile`, `_PracticeMetricRow`, `StackedProgressBar`. Tách mục tiêu khỏi “Mức ghi nhớ toàn bộ kho”. Dùng màu trung tính khi chưa làm. | Tổng số và danh sách theo đúng tập nguồn, kể cả hồ sơ N5 có mẫu N4. Phân biệt chưa làm, không sai, có lỗi. Chữ “Đang học” đạt C5 trên nền tối. |
| L04–L05 · [practice_history_screen.dart](lib/features/practice/presentation/practice_history_screen.dart) | `PracticeHistoryScreen`, `_AttemptRecordCard`, `_ErrorOverviewBanner`. Hiển thị riêng chưa hỗ trợ nhật ký, chưa làm và không khớp lọc. Giữ nhãn minh họa. | Thử Nói, Dịch khi chưa có và khi đã có trắc nghiệm. Không hứa lưu dạng bài chưa hỗ trợ. Đang tải hoặc lỗi không bị trình bày như thành tích bằng 0. |
| L07 · [sync_banner.dart](lib/features/learning/presentation/sync_banner.dart), [notebook_screen.dart](lib/features/learning/presentation/notebook_screen.dart), [profile_screen.dart](lib/features/learning/presentation/profile_screen.dart) | Đồng nhất tên “Sổ học”. Chỉ trình bày trạng thái mà từng màn thực sự nhận. Nêu đúng ý nghĩa của nút đồng bộ hiện có. | Đối chiếu 6 dòng bảng L07 trong đặc tả. Không ghi “Đã sao lưu” khi chỉ biết 0 mục chờ. Thử 0 mục chờ và 1 xung đột. Nơi có dữ liệu xung đột phải hiển thị cảnh báo, nơi thiếu dùng nhãn trung tính và ghi thiếu hụt X5. |

**Rủi ro và kiểm tra:** số liệu tạm, lỗi tải hoặc xung đột có thể bị che bởi giá trị mặc định. Chỉ dùng `AsyncValue` đã có trong màn để chọn cách trình bày. Không thêm đăng ký provider, thay listener, timer hoặc quy tắc hợp nhất. Chạy K1, K2, K3, K5. Giữ diff L07 trong hồ sơ tách biệt với phần L06.

### Giai đoạn 7 · Xác thực và hồ sơ

| Mã và file dự kiến | Thành phần và việc cần làm | Tiêu chí nghiệm thu |
|---|---|---|
| A03–A04 · [auth_screen.dart](lib/features/auth/presentation/auth_screen.dart) | `AuthScreen` dùng chung đăng nhập và đăng ký. Nhóm trường, hướng dẫn mật khẩu một lần, nhãn preview và lỗi gần trường. | Giữ email sau lỗi, hiện/ẩn và dán mật khẩu, xác nhận mật khẩu, khóa khi đang gửi. Không đổi quy tắc nhập hoặc phương thức xác thực. |
| A05 · [email_verification_screen.dart](lib/features/auth/presentation/email_verification_screen.dart) | `EmailVerificationScreen`. Phân biệt về đăng nhập với gửi lại thư. | Giữ xử lý giới hạn, chờ và lỗi, không tự xác nhận tài khoản. |
| A06–A07 · [forgot_password_screen.dart](lib/features/auth/presentation/forgot_password_screen.dart), [reset_password_screen.dart](lib/features/auth/presentation/reset_password_screen.dart) | `ForgotPasswordScreen`, `ResetPasswordScreen`. Làm rõ mô phỏng trước và sau thao tác, giữ thông báo trung tính cho tài khoản thật. | Preview không hứa gửi thư hay đổi mật khẩu thật. Kiểm tra lỗi, hết hạn khi có phản hồi, thành công và đường quay lại. Không lộ token hoặc thay cổng khôi phục phiên. |
| L06 · [profile_screen.dart](lib/features/learning/presentation/profile_screen.dart) | `ProfileScreen`. Tách form hồ sơ khỏi theme áp dụng ngay, đồng bộ và đăng xuất. Dùng lại điều khiển và nút lưu hiện có. | Thử 0, 1, 1.440 và 1.441 phút, đối chiếu validation trước sửa. Đổi theme không lưu form. Đăng xuất lỗi có phản hồi, chuyển tài khoản không lộ dữ liệu trước. |

**Rủi ro và kiểm tra:** điều hướng xác thực, callback bất đồng bộ, bàn phím và rò rỉ trạng thái giữa tài khoản. Giữ nguyên controller, focus node, route và cổng phiên. Chạy K1, K2, K3. Email thật và phục hồi bằng liên kết cần bằng chứng riêng, không dùng preview để kết luận.

### Giai đoạn 8 · Kiểm tra hồi quy và bàn giao

**File sửa:** không mặc định sửa thêm. Nếu phát hiện lỗi, gắn về đúng mã, file và giai đoạn. Chỉ sửa trong phạm vi người dùng đã giao.

- Đối chiếu hành trình Hôm nay → nhập → kết quả → chi tiết → lưu → luyện → lịch sử và Back với bản trước sửa. Thử thêm Tra cứu → bộ lọc → chi tiết → ghi chú → Sổ học. Chỉ báo cáo phần đã chạy.
- Đối chiếu demo và connected riêng. Chỉ chạy luồng có ghi dữ liệu trên môi trường thử đã được cho phép. Không yêu cầu triển khai dịch vụ hay migration để nghiệm thu UI.
- **Nghiệm thu:** chạy ma trận mục 5 cho phần được giao. Không có lỗi build, phân tích kiểu, lint, runtime hoặc console mới. Không có diff ngoài phạm vi, thay đổi contract hay mất chức năng. Có báo cáo kèm bằng chứng và danh sách phần chưa đạt. Thiếu môi trường phải ghi “chưa kiểm chứng”, không suy ra đạt.

## 4. Những phần phải dừng để duyệt riêng

Các mục dưới đây giữ nguyên mục tiêu của [đặc tả](UI_UX_CHANGE_SPEC.md). Không đưa việc chỉnh logic vào kế hoạch UI thuần. Nếu phần bị chặn nằm trong màn được giao, chỉ thực hiện phần tách biệt được và báo cáo mức hoàn thành từng tiêu chí.

| Mã | Căn cứ trong mã nguồn | Ranh giới khi triển khai |
|---|---|---|
| X1 · I02, I04, Q2 **đã xác nhận tách** | [SentenceReviewScreen](lib/features/analysis/presentation/sentence_review_screen.dart) hiện dùng `busy` để khóa nút. `isAiConnected` phụ thuộc cấu hình và use case. Có hạn mức nhưng chưa có tín hiệu mạng độc lập tại màn. | Không đổi điều kiện khóa nút khi rỗng, quá giới hạn, hết lượt hay mất mạng. Không thêm cơ chế phát hiện mạng. Chỉ ghi nhãn và ưu tiên thị giác từ dữ liệu hiện có. Chưa nghiệm thu đầy đủ Q2. |
| X2 · H02–H05, L01 | Nút lưu nằm trong [LearningControls](lib/features/learning/presentation/learning_controls.dart). Form ghi chú ở màn chi tiết, lỗi đọc hiện chỉ có chữ. Bộ lọc và một số lối vào có callback nội bộ. | Không sao chép callback để tạo bookmark thứ hai, thêm nút tải lại, thay điều khiển lọc bằng luồng mới hoặc tạo tab mới có controller. Chỉ dùng lại nguyên điều khiển và hành động đã có. Cần duyệt nếu buộc đổi giao diện công khai hoặc thêm handler. |
| X3 · I01, I06 | Chọn câu mẫu hiện điền ô nhập. [Kết quả trống](lib/features/analysis/presentation/sentence_result_screen.dart) gọi `popUntil` về route đầu. | Không tự thêm hành vi cuộn hoặc chuyển tab. Kiểm tra vào từ Hôm nay và Tra cứu. Nếu trở về sai tab, ghi lại đường tái hiện, dừng trước khi sửa routing. |
| X4 · P04 | [Màn luyện](lib/features/practice/presentation/practice_screen.dart) tách nộp, bỏ qua và làm lại. Lỗi có thể chỉ có thông điệp chung. | Không đổi handler hoặc suy loại lỗi từ chuỗi để gắn nhãn “Thử lưu lại”. Chỉ dùng nhãn này khi biết đúng thao tác. Thiếu tín hiệu hoặc không bảo toàn ID thì dừng. |
| X5 · L02, L07 | [pendingSyncProvider](lib/app/providers.dart) loại xung đột. Hồ sơ không có đủ thông tin như Sổ học. Nút mô phỏng có thể tác động hàng đợi ghi chú. | Không thêm provider, sửa worker, chuyển chức năng bấm banner thành điều hướng, xóa nút mô phỏng hay kích hoạt nó trên tài khoản thật. Tách riêng yêu cầu thiếu tín hiệu đồng bộ. |
| X6 · Các test phụ thuộc nhãn | Một số widget test tìm theo chữ thay vì key. | Nếu nhãn đã duyệt làm test cũ thất bại, chỉ ra assertion cụ thể và xin xác nhận phạm vi sửa test nếu chưa được giao. Không xóa, bỏ qua hoặc hạ yêu cầu kiểm thử để báo đạt. |

## 5. Kiểm tra bắt buộc khi được giao triển khai

### 5.1. Bộ test đã tìm thấy

| Nhóm | File kiểm tra hiện có | Mục đích đối chiếu |
|---|---|---|
| K1 | [app_shell_test.dart](test/presentation/app_shell_test.dart), [app_test.dart](test/presentation/app_test.dart) | Tab, cuộn, Back, lọc, ghi chú và cô lập tài khoản |
| K2 | [stitch_ui_test.dart](test/presentation/stitch_ui_test.dart) | Khôi phục phiên, skeleton, cache, Sổ học, cỡ chữ và theme |
| K3 | [auth_ux_and_settings_test.dart](test/presentation/auth_ux_and_settings_test.dart), [sign_out_controller_test.dart](test/presentation/sign_out_controller_test.dart), [grammar_boundary_test.dart](test/presentation/grammar_boundary_test.dart) | Form, theme, xác thực, đăng xuất, trạng thái kho |
| K4 | [sentence_flow_test.dart](test/presentation/sentence_flow_test.dart), [personal_test.dart](test/presentation/personal_test.dart) | Câu, chi tiết, lưu và dữ liệu cá nhân |
| K5 | [ocr_ai_practice_flow_test.dart](test/presentation/ocr_ai_practice_flow_test.dart) | OCR, span, yêu cầu xử lý lại, bài luyện, lịch ôn và tiến độ |
| K6 | [practice_flow_test.dart](test/presentation/practice_flow_test.dart) | Luồng bài mẫu, nói và phản hồi |

Đã đọc cấu trúc và ca kiểm thử, chưa chạy các bộ trên trong lượt lập kế hoạch. Tên test không chứng minh mức bao phủ hoặc hoạt động thật của dịch vụ.

### 5.2. Trình tự kiểm tra kỹ thuật

Theo [hướng dẫn phát triển](documents/development/GETTING_STARTED.md) và [CI](.github/workflows/checks.yml), dùng SDK được ghim và dependency đã có. Các lệnh dưới đây dành cho lượt triển khai sau này.

| Thời điểm | Kiểm tra |
|---|---|
| Trước làm | `git --no-optional-locks status -sb`, `git rev-parse --short HEAD`, `git diff --stat`, `git diff --cached --stat`, xác nhận SDK và thay đổi có sẵn. |
| Sau từng phần | `git diff -- <đường-dẫn-được-giao>`, `git diff --check`, rà file chưa theo dõi và staged. Soát callback, public interface, key, route, validation và phần logic nằm chung widget. |
| Cuối từng giai đoạn có sửa | `dart format --output=none --set-exit-if-changed lib test integration_test test_connected`, `flutter analyze --no-pub`, `flutter test --no-pub <đường-dẫn-test>` cho từng nhóm liên quan. So sánh lỗi trước/sau. Không tự định dạng lại file ngoài phạm vi. |
| Khi kiểm tra bản bàn giao | `flutter test --no-pub` và `flutter build apk --debug --dart-define-from-file=config/demo.example.json`. Nếu có thiết bị, đối chiếu [m2_demo_test.dart](integration_test/m2_demo_test.dart). Chỉ chạy kiểm thử connected đúng môi trường thử được phép, không dùng kết quả demo thay thế. |

### 5.3. Ma trận giao diện

| Phạm vi | Kích thước logic và thao tác | Kết quả cần đạt |
|---|---|---|
| Điện thoại | 320 × 640, 360 × 800 và 800 × 360 dp. Bàn phím Nhật mở/đóng, xoay ngang, Back. | Không tràn, mất ký tự, che lỗi hoặc nút cuối. Cuộn được tới ô sửa. H01 kiểm tra riêng ở 360 × 800, tỷ lệ 1,0. |
| Tablet | 1024 × 768 dp, thử tỷ lệ chữ 1,4. | Cột đọc căn giữa, rộng tối đa 640 dp theo đặc tả. Nhóm trạng thái và bộ lọc không vỡ hàng. |
| Desktop | Cửa sổ rộng 1.440 × 900 dp trong môi trường kiểm tra bố cục Flutter nếu có. Thử bàn phím và tiêu điểm khi môi trường hỗ trợ. | Đây là cỡ đề xuất để kiểm tra chiều rộng, không chứng minh ứng dụng chạy native desktop. Không tạo nền tảng hoặc thêm dependency. Thiếu môi trường thì ghi chưa kiểm tra. |
| Mọi nhóm | Sáng, tối, theo hệ thống. Chữ 1,0, 1,4 và 2,0. Kiểm tra vùng chạm, nhãn, thứ tự focus, lỗi và trạng thái tải, rỗng, thành công, khóa, preview. | Vùng chạm ≥ 48 × 48 dp, chữ và chỉ báo đạt C5. Không lệ thuộc riêng màu. TalkBack trên Android thật đọc đúng tên, vai trò, trạng thái và không lặp icon. Ghi rõ tổ hợp thực sự đã thử. |

## 6. Mẫu báo cáo sau mỗi phần

| Nội dung | Bằng chứng cần ghi |
|---|---|
| Phạm vi và thay đổi | Giai đoạn, mã đặc tả, SHA nền, nội dung trước và sau, ảnh cùng điều kiện nếu có |
| File đã sửa | Đường dẫn, lý do, phạm vi diff, xác nhận không ghi đè phần có sẵn |
| Logic giữ nguyên | Props, callback, state, route, API và kết quả nghiệp vụ đã đối chiếu, kèm cách xác minh |
| Kiểm thử | Lệnh, thiết bị, mode, kích thước, theme, tỷ lệ chữ, kết quả đạt, lỗi mới, lỗi cũ, bị chặn và chưa thử |
| Rủi ro còn lại | Mã X hoặc phát hiện mới, ảnh hưởng, điều kiện cần xác nhận, tiêu chí chưa đạt |
| Bước tiếp theo | Đề xuất một phần cụ thể rồi dừng. Không tự động chuyển giai đoạn, commit, push hoặc merge. |

**Tài liệu đối chiếu:** [AGENTS.md](AGENTS.md), [README](README.md), [PRD tổng thể](documents/planning/PRD-BUNLY-Full-Function-Baseline.md), [M2](documents/planning/PRD-M2-Architecture-Base.md), [M3](documents/planning/PRD-M3-AI-Offline-Testing.md), [kiến trúc](documents/development/ARCHITECTURE.md), [ma trận hạ tầng](documents/development/INFRASTRUCTURE-SETUP-MATRIX.md), [phân công và nghiệm thu](documents/planning/BASELINE-DELIVERY-OWNERSHIP.md), [vai trò CLI](documents/roles/CLI-Environment-Maintainer.md), [tham khảo môn học](CROSS_PLATFORM_CAPSTONE_KNOWLEDGE_PACK.md). Các kế hoạch và tiêu chí môn học không cấp quyền thay đổi hệ thống.
