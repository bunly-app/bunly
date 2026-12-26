# Bunly · Điểm dừng ngày 22/12/2026

Kế hoạch 01–08 đã duyệt, đang thực hiện. Kiểm tra hạn mức Codex cả hai cửa sổ trước, dừng nếu bất kỳ cửa sổ nào còn 10% hoặc ít hơn. Tránh chạy trùng lượt, build hoặc ADB. Xem lại HEAD, trạng thái Git, diff và log thật. Lịch tự động nội bộ tiếp tục khi còn việc độc lập. Tắt lịch nếu xong, chủ sản phẩm bảo dừng hoặc chỉ còn việc chờ người dùng.

> Đây là nhật ký thử nghiệm nội bộ trước khi phát hành. Xem [trạng thái bản công khai](../../../BUNLY-STATE.md) để kiểm tra các tính năng có trong APK tải về.

## Lượt huấn luyện và sửa nhập câu · 22/12

- dev, HEAD 30bf283, giữ cây làm việc cũ. Không commit, push, cloud, mở khóa, bật mic hay mở thư viện cá nhân. Dữ liệu ghi nhận dưới đây thuộc bản phát triển sau M2.
- T03/Q12. Bảng viết tự nhận sau khi ngừng nét 430 ms, bỏ kết quả cũ, gợi ý trên vùng viết, chạm để chèn vào vị trí chọn và xóa nét. Giữ bảng mở tới khi chọn Viết xong. Ngữ cảnh ngay trước con trỏ tối đa 20 ký tự trong ứng dụng, gửi qua kênh Android cục bộ. [Digital Ink](https://developers.google.com/ml-kit/vision/digital-ink-recognition/android) nhận nét, hiển thị thêm へ khi có ヘ sau cụm chữ. Widget kiểm thử 週末 → 映画を見たいです. A11 bản apk24 dùng nét giả lập 日本 rồi へ đã nối thành 日本へ, bảng vẫn mở. Không gửi câu, không thử giọng thật.
- Giao diện dùng [Montserrat](https://github.com/JulietaUla/Montserrat/tree/master/fonts/ttf) 400–900 dạng tĩnh với OFL và chữ Nhật dự phòng. Bản biến thiên hiện quá mảnh trên A11, đã đối chiếu tiêu đề và nội dung trên bản tĩnh.
- T03/T06/Q05–07. Tách xin quyền khỏi thu âm, chạm lần sau mới bắt đầu, kiểm tra quyền bị từ chối, chờ quá hạn, hủy khi đổi người học hoặc ra nền và bỏ kết quả trễ bằng bộ giả. T07 bổ sung phản hồi phủ định 〜たい, phân biệt xin phép và cấm, nghĩa vụ và lựa chọn. T08 chỉ có [công cụ đánh giá](11-EVALUATION.md) với dữ liệu giả, chưa huấn luyện phân loại lỗi ngữ pháp.
- T09. Kiểm thử không khớp, nhiều mẫu, tiếp tục sửa, sửa một ký tự giữ nguyên phần còn lại bằng callback giả. [Mô hình đọc một chữ](12-OCR-MODEL.md) đã huấn luyện bằng chữ kết xuất và 9.668 mẫu thật tách từ sách. Không thay ML Kit đọc dòng. Kết quả Dart trên máy tính trong build/tutor/glyph/dart5.log và audit5.log. Đúng đầu 7.317/9.225 trên bộ đã xem trong quá trình chỉnh ảnh, 884/2.094 trên bộ độc lập. Không suy diễn ra camera hay chữ viết tay. Dữ liệu sách chỉ có ở build/tutor/glyph. Tái lập bằng lệnh trong 12.

## Bản hiện tại trên A11

- Đã chạy format 160 tệp không đổi, analyze sạch (build/tutor/a26.log), 186/186 test (t26.log), git diff --check sạch. Gradle ARM32 thành công (apk25.log), SHA-256 bản cài trên A11 trùng file build/bunly-a11/app/outputs/apk/release/app-release.apk là `48568b95bcd22c7d6e93809e0509bfb14d132de65f725ed0ff9ea58db3a628aa`. Chỉ có app.bunly.bunly. Cài đè giữ dữ liệu, mở lạnh thành công. APK có các thư viện Vosk, Digital Ink, tệp CNN, 6 phông Montserrat và OFL. Đây là APK riêng cho A11, chưa phải gói phát hành đa ABI.
- Bản apk24 từng cuộn khi khoanh vùng nhỏ và thất bại với góc xoay trên biển ga. Bản apk25 giới hạn ngưỡng kéo riêng ở vùng ảnh, bỏ qua phần đệm trong suốt khi xoay. A11 thử ảnh mẫu Ga Tokyo, kéo chéo quanh 東 ở góc hiệu chỉnh 8°, nhận 乗, ル, 東. Chọn đáp án thứ ba đã điền đúng 東, thấy nút sửa, thoát về Học. Các ảnh chụp kiểm chứng cục bộ build/tutor/east25.png, chosen25.png và joined24.png. Một lần sửa thành công không đo được OCR toàn câu.
- Kết thúc thao tác A11 xác nhận hai lần mScreenState=OFF, mWakefulness=Dozing, pin 35,9 °C. Không đổi cài đặt hệ thống. Không tự mở khóa.

## Bản trước trên A11

- USB đã giữ sáng trong lúc chạy, mStayOn=true. Cuối lượt apk12 đo pin 33,5 °C, tắt màn hình và xác nhận hai lần mScreenState=OFF, mWakefulness=Dozing. Không thay đổi cài đặt hệ thống.

- Đã cài cập nhật thành công bản apk12 vào đúng gói cũ, giữ dữ liệu, mở lạnh 2597 ms. Kiểm tra chỉ có app.bunly.bunly. SHA256 A13BFAC37F82F1F93CFC9A49DDF63418F8CD84BDA56C09238225B89C11C05594 tại build/bunly-a11/app/outputs/apk/release/app-release.apk. Đã xác nhận ba thư viện ARM, Vosk, PCM. Log build/tutor/apk12.log. Thử Học → Có gia sư → 〜てもいい → Thử đặt câu, hiện cảnh bảo tàng và ba cách nhập. Ảnh catalog12.png, museum12.png và prompt12.png trong build/tutor. Số liệu âm thanh, nét viết bên dưới thuộc những bản trước, chưa thử mic thật.
- Kết quả mới nhất build/tutor/a15.log sạch, t15.log đạt 169/169, format 154 file không thay đổi. T09 kiểm thử widget bằng bộ nhận ảnh giả, catalog 90 mẫu thật. Sửa 映画を見たぃです。 thành 映画を見たいです。 rồi đối chiếu cục bộ, xem chi tiết và mở đúng gia sư 〜たい với ô nhập trống. Không đo chính xác OCR từ bài này.

## Bản apk9 trước đó và môi trường

- Nhánh dev, HEAD 30bf283, cây làm việc có thay đổi chưa commit trước lượt này, gồm các báo cáo, bộ 72h và mã Flutter. Không reset, dọn, commit, push, phát hành hay thay đổi cloud. Không thay bản GitHub v0.4.0. Đây là thử nghiệm riêng sau M2.
- Flutter 3.35.7, JDK 17, Android 12 API 31 armeabi-v7a. APK nội bộ APP_MODE=demo, một gói app.bunly.bunly. Không dùng bản ARM32 này làm bản phát hành Play. Build thành công trong build/tutor/apk9.log bằng scripts/build-museum-a11.ps1 mặc định offline. File build/bunly-a11/app/outputs/apk/release/app-release.apk có SHA256 D9EA7AC3E87CC20186B3D7C17C52D44BD9A15348CE44CC99C31061FA4E08208E. Đã kiểm tra thư viện ARM libdigitalink, libvosk, libjnidispatch, PCM và các thành phần model. Cập nhật tại chỗ adb install -r thành công. am start -W báo COLD 2846 ms. Kiểm tra danh sách chỉ có một gói Bunly. Chốt mScreenState=OFF, mWakefulness=Dozing, pin 33,2 °C. Người dùng sau đó tự bật lại máy, muốn giữ sáng trong lúc chạy. Khi USB cắm, máy báo mStayOn=true, không cần thay cài đặt. Không đánh thức hay mở khóa. Cuối lượt vẫn tắt màn hình và xác nhận OFF. Không tự dùng mic, không xem ảnh cá nhân.
- Chỉ được tải miễn phí Vosk Nhật, thư viện Android cần thiết và gói Digital Ink Nhật trên máy. Gói Vosk 0.22 ở build/tutor/models ngoài Git, nếu mất chạy scripts/prepare-tutor-voice.ps1 trước khi build. Script kiểm tra SHA256 và dùng ffmpeg có sẵn để chuyển clip phim đi kèm sang PCM. Chỉ dùng -ResolveAndroidDependencies nếu thật sự thiếu thư viện Android được phép. Đã sửa lỗi build PowerShell và R8. Không tải thêm dữ liệu, công cụ hoặc font khi chưa có quyền.
- Kiểm chứng trong build/tutor/a11.log không có vấn đề, t11.log 166/166 qua. Dart format kiểm tra 154 file ở lib test integration_test test_connected tool/ocr tool/tutor, không thay đổi. Git diff --check qua. Không chạy test_connected, push, SQL hay cloud. Thư mục build chứa bằng chứng tạm thời, không đưa vào Git.

## Những gì đã thử

- T01–T05 và T07. Học → Có gia sư → 〜たい → Thử đặt câu. 90 mục giữ nguyên ID gồm 10 bài thử, 40 đề và 93 phương án. Đã kiểm tra bằng test 10 ID, mẫu, cấp, clip tra cứu và tất cả đáp án biên soạn. Xem [phiếu rà tiếng Nhật](10-REVIEW.md) sinh từ tool/tutor/review.dart. Tám kiểu tranh CustomPainter chọn theo cảnh. Dùng luật cục bộ, chấp nhận thêm biến thể có giới hạn. Không chấm tùy ý mọi câu tiếng Nhật, chưa có duyệt độc lập. Không coi đây là 10 bài đã nghiệm thu.
- T03. Tiến độ cá nhân lưu cục bộ theo namespace, chủ sở hữu và ID ở personalRecords/local_tutor_v1. Cờ help lưu trước khi tiết lộ gợi ý. Mở lại sau gợi ý phải đổi cảnh mới được ghi nhận tự lập. Hỗ trợ luyện lại. Test riêng cho lưu giữa phiên, tránh chấm mẫu âm, hủy và phản hồi trễ bằng adapter giả.
- T02/T06. Vosk Android 0.3.75 + JNA 5.18.1. Nút dạng sóng trong 〜たい chỉ giải mã âm thanh đi kèm. A11 bản apk9 đọc đúng 映画を見たいです sau 13866 ms, PSS sau nhận 258190 KB. Xem build/tutor/lesson9.png và voice9-result.png. Bản apk6 trước đó 13372 ms và 7459 ms khi đã nạp, cùng một mẫu. Không suy ra realtime, p95 hoặc độ chính xác với giọng người. Bản apk9 đã tách thu và giải mã theo khối, có dừng, hủy và giải phóng model khi rời bài. Chưa đo mic thật. Người dùng phải tự mở mic nếu muốn kiểm chứng.
- T06. ML Kit Digital Ink 18.1.0, gói Nhật đã tải. Bản apk4 nhận 日本 từ nét thử. Trên apk6 tự vẽ bằng nét lập trình và chọn ứng viên thứ hai 日本人 vì đầu danh sách là 日本一, thêm です ở lượt sau ra 日本人です. Không nộp câu thử. Xem build/tutor/ink-test.png, ink-desu.png và ink-sentence.png. Đây là thử chức năng nhiều lượt, chưa đo chất lượng chữ người dùng.
- Q08. Đã ngắt phân tích cloud và cầu nối USB mặc định. Chặn tạo hàng đợi và gửi dữ liệu học kể cả khi đăng nhập, giữ hàng đợi cũ. Đăng nhập và tải kho công khai ở chế độ connected vẫn tách riêng. Đã thử provider với tài khoản giả và Drift trong bộ nhớ, chưa kiểm tra bắt lưu lượng thiết bị hoặc backend thật.
- T09. tool/ocr/score.dart tính CER theo tổng ký tự Unicode, bỏ khoảng trắng, giữ dấu câu, đếm cả kết quả trống. So crop, contrast và guided theo cùng bản chuẩn. Bỏ full vì dùng cách chấm khác. Chạy dart tool/ocr/score.dart --fixtures <log-UTF8> với log BUNLY_OCR của tool/ocr/bench.dart. Thay --fixtures bằng JSON danh sách id, source, target, group, rights, reviewed=true, tuned=false khi có 6 nguồn độc lập mỗi nhóm station, rules, menu, print, vertical. Bài test dữ liệu nhân tạo chỉ xác nhận công thức. Chưa có 30 ảnh được phép, chưa công bố cải thiện OCR.

## Sau lần người dùng bật lại màn hình

- Q05 và Q12. Đã thêm test nhấn hai lần, lỗi ghi rồi thử lại mà vẫn giữ câu. 10 bài mở và quay lại ở 320 × 640, cỡ chữ 200%, nền tối, giảm chuyển động. build/tutor/t12.log qua 168 test. Bài chưa duyệt chỉ bật khi debug hoặc khi build nội bộ với BUNLY_TUTOR_PREVIEW=true trong scripts/build-museum-a11.ps1. Bản release thông thường ẩn bài thử.
- Câu thử Nhật ngữ không rời thiết bị. Tự kiểm tra giọng thật cần người dùng chủ động chạm Nói, đọc thông báo quyền, tự cấp quyền nếu muốn rồi chạm lại. Không dùng câu thật để huấn luyện.

## Lượt tiếp theo

1. T09 ưu tiên bộ kiểm tra OCR ảnh thật có quyền sử dụng, độc lập bốn ảnh demo. Thu thập và kiểm tra nhãn trước khi cân nhắc huấn luyện bổ sung. Tách chữ in hiện đại, sách cũ, ảnh đường phố và nét viết tay. Không tinh chỉnh trực tiếp theo bộ audit đã báo cáo. Đo cả lỗi ở cấp câu. Không mở ảnh cá nhân.
2. T07 kiểm toán từ đồng nghĩa và câu lệch tình huống. Giữ trạng thái chờ duyệt từng bài. T08 chờ duyệt tiếng Nhật trước khi gán nhãn hay huấn luyện bộ phân loại lỗi. T10 tổng hợp theo 07-QA và kiểm tra điều hướng, bàn phím, quyền riêng tư.
3. Nếu chỉ còn việc người dùng cần thực hiện thì tắt lịch. Không tự ghi âm hay thử giọng. Không bật lại màn hình đã tắt.
