# Bunly · Trạng thái dự án và hướng dẫn kiểm thử

**22/12/2026 · Android 0.5.0-preview.1 · nhánh dev · bản demo lưu trên máy**

[APK và SHA-256 trên GitHub](https://github.com/bunly-app/bunly/releases/tag/android-0.5.0-preview.1) · [Mã đúng phiên bản](https://github.com/bunly-app/bunly/tree/android-0.5.0-preview.1) · [Kịch bản 90 giây](#demo) · [Kiểm thử toàn ứng dụng](#flows) · [Việc nên làm tiếp](#next)

## Current State Summary · Bản này làm được gì?

Bunly giúp người Việt học ngữ pháp Nhật. Một lượt học tốt là **chọn mẫu → thử nói, viết hoặc gõ → hiểu lỗi → dùng lại ở hoàn cảnh khác**. Người nhận dự án nên chạy thử bài 〜たい trước khi đọc kiến trúc. Đừng dùng tiến độ của tài khoản đã học hết để quay video luồng lần đầu.

| Khu vực | Thực tế của APK này | Giới hạn cần nói rõ |
|---|---|---|
| Kho ngữ pháp | 90 mẫu, 45 N5 và 45 N4, nghĩa Việt, cấu trúc, ví dụ, tìm kiếm, lọc, lưu, lật thẻ | Chỉ 10 mẫu có bài đặt câu nhiều tình huống. Nội dung thử nghiệm còn chờ duyệt tiếng Nhật |
| Gia sư | 10 mẫu × 4 đề, nhận câu theo quy tắc, báo một số lỗi cụ thể, nhớ chặng theo người học | Câu đúng ngoài danh sách có thể bị từ chối. Chưa có LLM hội thoại tự do hay mô hình tự huấn luyện để chấm ngữ pháp |
| Nhập liệu Android | Gõ, nhận nét Nhật theo cụm bằng Digital Ink, nhận tiếng Nhật bằng Vosk theo lượt, tự nghe bản thu ngắn | Vosk giải mã giọng thành chữ. Chưa đo chất lượng với người thật hay chấm phát âm. Tiếng Việt tùy khả năng nhận giọng ngoại tuyến của Android |
| Ảnh | ML Kit đọc dòng, chọn vùng, hiệu chỉnh, sửa chữ với CNN 462 ký tự. Có bốn biển thật kèm nguồn và một biển minh họa | CNN chỉ gợi ý một chữ in đã khoanh. Không thay bộ nhận dòng và không dùng để chấm nét tay |
| Bài tập | 90 câu trắc nghiệm và 90 điền khuyết, bàn phím hoặc chọn từ khi có, bài dịch có đối chiếu, sổ lỗi, ôn theo lịch | Gõ là cách trả lời. Chưa có ngân hàng bài dịch mở hay chấm tự nhiên, đúng ý, đúng mẫu bằng AI |
| Lưu trữ | Drift/SQLite cục bộ, tiếp tục bài, hồ sơ, trạng thái học, ghi chú, lịch sử | Hai điện thoại không tự chia sẻ tiến độ. Chỉ có mã Web riêng cho bảo tàng, cầu nối từ bản này đã tắt |

## Important Context · Chọn đúng bản trước khi thử

1. Muốn thử nhanh, tải **bunly-0.5.0-preview.1-offline-armeabi-v7a.apk** cùng tệp `.sha256` từ release ở đầu trang. APK ký thử, Android API 24 trở lên và phải có **armeabi-v7a** trong danh sách ABI. Kiểm tra bằng `adb shell getprop ro.product.cpu.abilist` nếu cài không được. Android chỉ chạy 64 bit cần build riêng.
2. Kiểm tra bằng `Get-FileHash .\bunly-0.5.0-preview.1-offline-armeabi-v7a.apk -Algorithm SHA256` và so với tệp đi kèm. Chọn đúng thiết bị trong `adb devices -l`, cài bằng `adb -s SERIAL install -r .\bunly-0.5.0-preview.1-offline-armeabi-v7a.apk` với SERIAL của máy thử. Cùng mã gói `app.bunly.bunly`. Nếu chữ ký khác, dừng và dùng máy thử khác hoặc bản cùng khóa. Gỡ app làm mất dữ liệu học cục bộ.
3. Mở **Bunly**. Demo vào thẳng **Học** bằng tài khoản cục bộ. Không cần tài khoản cloud. Không yêu cầu người thử đọc thông tin riêng hay mở ảnh cá nhân. Vosk Nhật đi kèm APK. Lần đầu dùng Viết có thể cần mạng để tải gói nhận nét Nhật của Google, sau đó thử lại ở chế độ máy bay.
4. **Khác bản nội bộ trên Samsung A11** — 218 MP3 tổng hợp Windows và PCM dùng thử giọng chưa được xác nhận quyền phân phối. Bản công khai ẩn phát câu mẫu, nghe chậm, so sánh với mẫu, tự đọc câu mới và nút thử PCM. Vẫn có thể tự thu rồi nghe lại, và dùng Vosk. Một số ảnh và nhật ký trước đây có nút không còn trên bản này.

<a id="demo"></a>
## Demo 90 giây cho người mới

| Thời gian | Bấm và nhập | Kết quả cần nhìn thấy |
|---|---|---|
| 0–15 giây | **Học → Có gia sư → 〜たい**. Nếu không thấy, xóa tìm kiếm và các bộ lọc. Chạm phần đổi đuôi rồi chọn **Thử đặt câu** | Hiểu 見ます → 見たいです. Mục tiêu là nói mình muốn làm gì |
| 15–35 giây | Nhập `映画を見ますたいです。` → **Trả lời** | Nhắc bỏ ます. Chưa cộng hoàn thành |
| 35–55 giây | Sửa thành `映画を見たいです。` → **Trả lời** | Chuyển từ cuối tuần sang quán ăn. Lặp nguyên câu về phim phải nhận phản hồi lệch ngữ cảnh |
| 55–75 giây | Tại quán ăn, tự nhập `うどんを食べたいです。` chưa bấm **Xem câu mẫu** | Chuyển **Đã vận dụng**. Nếu đã xem gợi ý, cần làm đề mới. Ở ga dùng `京都へ行きたいです。`, ở cửa hàng dùng `本を買いたいです。` |
| 75–90 giây | **Xong → Tiến độ** rồi trở lại chi tiết mẫu | Thành tích đặt câu độc lập tách khỏi tự đánh giá. Mẫu đã xong cho phép **Luyện lại** |

Nếu ứng dụng đang ở **Học tiếp**, làm đúng đề hiện ra. Không cần xóa dữ liệu để chạy lại. Với hội đồng, nên cho xem một lỗi thật và cách tự sửa trước khi mở các tiện ích.

<a id="flows"></a>
## Kiểm thử toàn ứng dụng · khoảng 25–35 phút

Dùng một máy thử, ghi phiên bản Android, ABI, mạng và trạng thái dữ liệu ban đầu. Đánh dấu **đạt**, **lỗi** hoặc **chưa thử** cho từng mã. Các dòng dưới là kỳ vọng kiểm thử. Phần bằng chứng cuối file ghi rõ những gì đã chạy.

### A · Học, tra cứu và giữ tiến độ

- [ ] **A1 · Học hôm nay.** Mở Học. Kiểm tra đề xuất, tên mẫu và hành động chính. Thử thoát giữa bài bảo tàng rồi vào lại. Logic chọn bài ưu tiên phiên dở, câu đến hạn, lỗi cũ, mẫu đánh dấu cần ôn, rồi bài mặc định. N5 có thể mở bảo tàng, N4 chọn câu theo cấp. Phiên nhanh tối đa hai câu. Khi thiếu câu phù hợp có thể trả về kho. Phần gợi ý gia sư có thể xuất hiện phía trên. Nếu đề xuất khác hướng dẫn, dùng **Bài luyện khác** để chọn trực tiếp.
- [ ] **A2 · Tra cứu.** Tìm `たい`, rồi `muốn`. Xóa ô tìm, lọc N5, N4, nhóm, **Có gia sư** và **Chỉ mẫu đã lưu**. Chọn bộ lọc vô nghiệm rồi xóa lọc. Số mẫu toàn kho là 90. Mở một mẫu có gia sư và một mẫu thường để so sánh. Trong mẫu có gia sư, mở rộng **Cách dùng và ví dụ**.
- [ ] **A3 · Sổ học.** Trong chi tiết, **Tự đánh giá & Sổ học → Lưu mẫu**. Chọn Đang học, Cần ôn hoặc Đã nắm. Viết ghi chú thử, lưu, vào **Sổ học → Ghi chú**, mở lại, sửa, hủy một lần rồi lưu. Lọc **Mẫu đã lưu** theo cấp và có ghi chú. Thử bỏ lưu, kiểm tra ghi chú riêng. Chỉ xóa ghi chú thử sau khi kiểm tra hộp xác nhận.
- [ ] **A4 · Lật thẻ.** Lọc trước, chọn **Lật thẻ**. Đoán nghĩa rồi bấm **Xem nghĩa**. Chọn **Đã nhớ** cho một thẻ và **Ôn lại cuối lượt** cho một thẻ khác. Chỉ thẻ quên cần lặp lại. Tối đa năm mẫu mỗi lượt. Lật thẻ là tự đánh giá, không tự tăng lịch ôn hay cấp thành tích gia sư.

### B · Gia sư và ba phương thức nhập

- [ ] **B1 · Chấm theo tình huống.** Làm kịch bản 90 giây. Với 〜てもいい, thử `写真を撮ってはいけない。` khi được yêu cầu xin phép, rồi sửa thành `写真を撮ってもいいですか。`. Tại thư viện tự gõ `パソコンを使ってもいいですか。`. Kiểm tra câu ngoài danh sách và câu không liên quan. Ghi riêng trường hợp người biết tiếng Nhật thấy đúng nhưng app từ chối.
- [ ] **B2 · Viết câu dài.** Trong bài 〜たい, chọn **Viết**. Vẽ 週末, ngừng khoảng 0,43 giây. Chạm gợi ý ngay trên bảng. Ô câu phải có 週末, vùng nét trống, bảng vẫn mở. Vẽ tiếp 映画 rồi を見たいです. Thử hoàn tác một nét, xóa nét và vẽ thêm khi gợi ý cũ chưa về. **Viết xong** rồi sửa bằng bàn phím và **Trả lời**. Không tự gửi hoặc tự ghi nhận hoàn thành khi chọn gợi ý. Nếu không thấy chữ đúng, gõ phần còn thiếu. Chất lượng nhận nét và kết quả chấm câu là hai lỗi khác nhau.
- [ ] **B3 · Nói theo lượt.** Người thử tự chọn **Nói → Tiếp tục**. Có thể từ chối quyền và tiếp tục gõ. Nếu vừa cấp quyền, chạm Nói lần nữa. Đọc `映画を見たいです`, bấm **Nói xong** hoặc chờ hết lượt tối đa 10 giây. Kiểm tra văn bản rồi mới gửi. Thử Hủy nghe và đưa app ra nền. Kết quả đến muộn không được ghi đè câu mới. Không lưu audio vào phiếu lỗi.
- [ ] **B4 · Tiếp tục đúng chặng.** Xem gợi ý ở đề tự lập, đóng màn rồi mở lại. Dù nhập đúng, lần có trợ giúp vẫn phải chuyển sang đề khác. Tự trả lời đúng một đề mới không trợ giúp mới tính hoàn thành. Mốc lưu gồm ID bài, chặng và cờ trợ giúp theo người dùng. Đừng kỳ vọng câu nháp hay nét vẽ còn sau khi đóng màn.
- [ ] **B5 · Đủ 10 mẫu.** Với mỗi mẫu dưới đây, kiểm tra ít nhất một câu đúng, một câu sai và một lần quay lại. Đề và đáp án từng chặng có ở [phiếu rà soát](documents/planning/bunly-tutor/10-REVIEW.md).

| Nhóm | Mẫu | Lỗi dễ bị bỏ sót |
|---|---|---|
| Mong muốn và dự định | 〜たい, 〜つもりだ | Ghép sai đuôi, nhầm muốn với dự định |
| Cho phép và cấm | 〜てもいい, 〜てはいけない | Xin phép thành cấm hoặc nhờ người khác làm |
| Nghĩa vụ và lựa chọn | 〜なければならない, 〜なくてもいい | Đảo ý bắt buộc và không cần |
| Kinh nghiệm và trạng thái | 〜たことがある, 〜ている | Chia sai thể た hoặc て, trả lời khác ngữ cảnh |
| Trình tự và đồng thời | 〜てから, 〜ながら | Làm lần lượt và làm cùng lúc bị đánh đồng |

### C · Bốn lựa chọn trong Học → Bài luyện khác

- [ ] **C1 · Bảo tàng · Hội thoại N5.** Chọn `写真を撮ってください。` để cố tình nhờ người khác chụp thay vì xin phép. Thử **Ai sẽ chụp ảnh?** khi xuất hiện, xem sự khác nhau về chủ thể và thử biến thể lớp học. Sửa đuôi thành `もいいですか`. Thoát giữa hai lượt rồi bấm **Học tiếp · 1 câu → Tiếp tục trên điện thoại**. Dùng **Ghép câu có gợi ý**, chọn フラッシュ → を → 使って → もいいですか → **Gửi câu**. Nhân viên từ chối flash là phản hồi của tình huống, không có nghĩa câu sai. Tiếp tục **Ôn 〜てもいい**, chọn “Tôi có thể chụp ảnh ở đây không?” và `撮って`, kiểm tra từng câu rồi xem tổng kết. Đối thoại chưa phải lượt quiz.
- [ ] **C2 · Đối đáp Nhật · Việt.** Chọn **Đi Phú Sĩ**. Trả lời ba lượt bằng cách gõ hoặc ghép `富士山へ行きます。`, `電車で行きます。`, `いいえ、まだです。`. Thử sai `電車へ行きます。` để kiểm tra phản hồi về phương tiện. Thử thêm **Hẹn xem phim** và **Ở bảo tàng**. Nếu có nút **Đáp tiếng Nhật**, kiểm tra bản nhận dạng trước khi gửi. Nếu có **Nói ý tiếng Việt**, thử nói “đi bằng tàu” ở câu hỏi phương tiện. Tiếng Việt dùng từ khóa để gợi ý. Đây là kịch bản theo lượt, không có hội thoại song công hay dịch tùy ý.
- [ ] **C3 · Vẽ trợ từ · Chuyến đi Phú Sĩ.** Vẽ hoặc chọn lần lượt へ, で, の cho hướng đi, phương tiện và quan hệ sở hữu. Thử **Hiện nét mẫu**, hoàn tác, xóa, **Kiểm tra nét viết**, chặng tiếp theo, xem lại chuyển động và mở đối đáp. Chỉ có ba trợ từ. Muốn viết cả câu, vào **B2**.
- [ ] **C4 · Tùy chỉnh bài luyện.** Chọn theo cấp độ, theo mẫu, đến hạn ôn hoặc từng làm sai. Chọn loại và số câu. Thử trắc nghiệm, điền khuyết bằng từ gợi ý và **Bàn phím Nhật** khi có. Làm đúng một câu, sai một câu rồi thử lại, bỏ qua một câu. Bấm **Kiểm tra đáp án → Câu tiếp theo → Xem tổng kết**. Đúng lần thử lại không được tính là đúng ngay. Nếu nhóm đến hạn trống, thử nguồn theo cấp độ trước.
- [ ] **C5 · Dịch Việt → Nhật.** Tại màn chọn phiên, cuộn đến **Dịch Việt → Nhật**, dịch “Tôi đã từng đi Nhật” thành `日本に行ったことがあります。`. Thử một câu thiếu こと, mở gợi ý, đối chiếu tham khảo rồi tự sửa. Bài nói cũ về leo Phú Sĩ có trong mã nhưng nút **Nói một câu** bị tắt cùng mic nhập liệu chung. Dùng B3 hoặc C2 để thử nói.
- [ ] **C6 · Thu và tự nghe.** Tại ví dụ có **Luyện nói theo**, mở bảng, tự chọn **Thu câu**, dừng, nghe giọng mình, thu lại và xóa. Thoát khi đang thu để thử dọn phiên. Giới hạn 10 giây. Đây là nghe lại trong phiên, không cấp điểm phát âm hoặc tự đánh dấu tiến độ.

### D · Quét hoặc nhập câu → tra cứu → lưu → luyện

- [ ] **D1 · Tách lỗi OCR khỏi lỗi đối chiếu.** Từ biểu tượng quét cạnh ô tìm của Học, dán `映画を見たいです。` vào **Xác nhận câu tiếng Nhật**. Bấm **Xác nhận và đối chiếu mẫu**. Mở **Xem chi tiết mẫu và ví dụ** để kiểm tra câu nguồn còn hiển thị. Quay lại, thử **Lưu mẫu**, **Lưu câu làm ghi chú**, kiểm tra Sổ học rồi mở **Luyện tập mẫu này**. Nếu có nhiều mẫu, chọn đúng mẫu để gắn câu. Thử `東京駅` và xác nhận có đường sửa khi không tìm thấy mẫu.
- [ ] **D2 · Ảnh công khai có sẵn.** **Thử ảnh mẫu → Đo OCR trên 4 ảnh**. So sánh cả ảnh với vùng chọn của Ga Tokyo, Lối đi bộ, Sân ga, Khu đất riêng. Mở từng kết quả, ghi dòng máy đọc, lỗi kỹ thuật và số ký tự phải sửa. **Đo lại** khi cần. Đây là kiểm tra hồi quy trên ảnh quen thuộc. Chỉ số không đại diện toàn bộ camera.
- [ ] **D3 · Chọn vùng và sửa một chữ.** Chọn Ga Tokyo, thử **Tìm dòng tiếng Nhật**, **Vùng gợi ý**, **Cả ảnh**, xoay, cân chữ, tăng tương phản và đảo màu. Khoanh sát 東 trong 東京, chọn **Nhận một chữ in**. Kiểm tra cả ba lựa chọn, bấm chữ khớp hoặc **Khoanh lại**. Quay về ô nhập, bôi đen một chữ sai rồi **Sửa một chữ từ ảnh vừa quét**. Kiểm tra chỉ đoạn chọn bị thay. Nếu không bôi đen, chữ mới chèn ở con trỏ.
- [ ] **D4 · Ảnh mới.** Người thử chủ động chụp một trang chữ in dùng thử hoặc chọn một ảnh công khai từ máy. Thử hủy trình chọn, chụp lệch, chọn một dòng, **Đọc vùng đã chọn**, sửa chữ trước khi đối chiếu. Nếu có nhiều câu, chạm từng câu để kiểm tra. So sánh với D1. Nên ghi riêng lỗi khoanh vùng, lỗi đọc, lỗi tách câu và lỗi nhận mẫu. Không đưa ảnh cá nhân lên GitHub.

### E · Kết thúc lượt và kiểm tra hồi quy

- [ ] **E1 · Tiến độ.** Xem **Tự đặt câu trong tình huống mới**, **Tự đánh giá** và **Bài luyện 7 ngày qua**. Đối chiếu kết quả B1 và C4. Lọc N5/N4, mở mẫu từng nhầm, sổ lỗi, lịch sử. Xem đáp án và kết quả lần đầu. Làm lại một câu sai rồi kiểm tra trạng thái đã khắc phục. Ghi riêng lỗi chưa đến hạn ôn. Đừng đổi đồng hồ hệ thống.
- [ ] **E2 · Hồ sơ.** Chạm biểu tượng hồ sơ trên thanh trên cùng, sửa tên thử, N5/N4, mục tiêu và phút/ngày. Thử 0 rồi 15, lưu và mở lại. Chuyển Sáng, Tối, Theo hệ thống. Vào **Xem thử đăng nhập**, kiểm tra đăng ký, email, mật khẩu không khớp bằng dữ liệu giả. Đây là bản xem thử. Đăng nhập thật, xác thực email và khôi phục mật khẩu cần cấu hình riêng.
- [ ] **E3 · Mở lại ngoại tuyến.** Đóng app, mở lại. Đối chiếu ghi chú, hồ sơ, lịch sử và chặng học. Kiểm tra không có tiếng thu tự phát, micro tự mở hay ảnh cũ hiện lại. Thử đổi tab, bấm tab hiện tại để về đầu danh sách, Back từ Tiến độ hoặc Sổ học để về Học. Thử màn nhỏ và cỡ chữ lớn. Không xóa dữ liệu thật.
- [ ] **E4 · Web riêng.** Trên máy phát triển, chạy lệnh kiểm thử Web ở dưới. `tool/museum` có trình phân loại ý định cục bộ và máy chủ chuyển lượt. APK công khai không có **Học tiếp trên Web** vì `sceneBridgeProvider` trả về null. Không trình diễn đây là đồng bộ đa nền tảng. Đừng tự bật kênh truyền dữ liệu.

## Kết quả đã kiểm chứng và phần còn yếu

| Hạng mục | Bằng chứng | Cách hiểu |
|---|---|---|
| Mã nguồn xuất từ Git | Flutter 3.35.7, Dart 3.9.2, format 160 tệp, analyze sạch, 186/186 test Flutter, 6/6 test máy chủ Web | Gồm unit và widget với nhiều bộ giả. Không suy ra mọi chức năng phần cứng đều tốt |
| Hồi quy | Kiểm tra fixture B0 qua. Biên dịch Dart Web và chạy kiểm tra tình huống bảo tàng thành công | Chưa thử lại Web qua USB hoặc Supabase trên phiên bản này |
| A11 Android 12, bản nội bộ | Chọn 日本 rồi へ tạo 日本へ, bảng vẫn mở. Trên biển ga xoay 8°, 東 ở vị trí thứ ba, chạm để điền đúng. Widget giả lập ghép 週末 và 映画を見たいです | Bằng chứng trước khi tách gói âm mẫu. Chưa chạy APK công khai trên máy thật, chưa thử mic người thật |
| CNN trên máy phát triển | Bộ đã dùng điều chỉnh tiền xử lý có 7.317/9.225 đúng đầu (79,32%), 8.428 trong ba gợi ý (91,36%). Bộ kiểm tra mới có 884/2.094 đúng đầu (42,22%), 1.147 trong ba (54,78%) | Chỉ ký tự đã tách, nhãn tự động, trong bảng chữ biết trước. Không dùng làm tỉ lệ đúng khi quét cả ảnh, viết tay hay chấm câu |
| Phân phối | Bản ARMv7 ký thử, versionCode 5. Có trọng số CNN, thư viện Digital Ink, gói Vosk Nhật, Montserrat 400–900 và ảnh mẫu | Không phải bản Play Store. Checksum ứng với APK đính kèm. Build lại bằng khóa khác sẽ có hash khác |

**Nhận xét thẳng.** Nếu chỉ được sửa một chuyện, hãy giúp người học quay lại đúng việc hôm qua họ chưa làm được. Hiện giờ có thể chơi qua bảo tàng, vẽ ba trợ từ, lật thẻ và đóng app mà không biết mình đã tự dùng được mẫu nào.

1. **Gia sư dễ mất lòng tin nhất.** App cho nhập tự do nhưng lại kiểm tra bằng danh sách câu và một số quy tắc. Người học có thể viết đúng mà máy không nhận. Cần phân biệt “chưa đánh giá được” với “sai ngữ pháp”. Đây là lỗi sản phẩm nghiêm trọng hơn thiếu hiệu ứng.
2. **Bài hôm nay chưa có mục tiêu duy nhất.** Đề xuất gia sư, thẻ hôm nay và danh mục cạnh tranh nhau. Người đang học 〜たい có thể bị chuyển sang xin phép ở bảo tàng mà thiếu lời giải thích. Bốn công cụ luyện khác nằm sau một nút chung.
3. **OCR bắt người học làm quá nhiều việc.** Chọn ảnh, khoanh, xoay, sửa, xác nhận rồi mới đến ngữ pháp. Trên bộ mới, gần một nửa số lần không có chữ đúng trong ba lựa chọn. Thể hiện gợi ý như một phương án có thể bỏ qua. Không tự thay câu.
4. **Nói và viết chưa giúp sửa lỗi đủ rõ.** Nếu Vosk nghe nhầm, gia sư có thể đánh giá nhầm người học. Nếu chọn sai một cụm nét, phải quay về sửa văn bản. Cần hoàn tác cụm vừa chèn và giữ lại câu đang viết khi đổi chế độ. Đo lỗi nhận dạng riêng.
5. **Độ rộng chức năng vượt độ sâu.** Ba kịch bản, ba trợ từ, một đề dịch và 10 mẫu gia sư chưa tạo đủ biến thể cho cả tuần. Tăng số màn ở giai đoạn này dễ làm người dùng lạc hơn. Cần kiểm chứng người học có nhớ và chuyển ngữ cảnh vào ngày hôm sau.
6. **Đa nền tảng chưa liên thông.** Flutter dùng chung nhiều màn, nhưng Android gánh toàn bộ phần thú vị về nét và giọng. Trình diễn được máy chủ cục bộ chưa chứng minh học tiếp giữa hai thiết bị trong bản phân phối.

**APK từ bản xuất sạch** · 101.581.330 byte · SHA-256 `dc34a41d1972a5c5ef6a71b5bc858844483b44168b4b6c8acf2dedddb70e8360`. Đã xác minh chữ ký v2 và kiểm tra nội dung gói, bao gồm việc loại các bản thu thử cục bộ.

## Architecture Overview · Đường đi của dữ liệu

Flutter/Riverpod → màn hình → ca sử dụng Dart → giao diện kho dữ liệu → Drift hoặc adapter Android. Đọc `lib/main.dart` và `lib/app/providers.dart` trước để biết phần nào đang thực sự nối vào app. Thêm tính năng theo cấu trúc sẵn có, giữ nghiệp vụ thuần Dart, đặt phụ thuộc nền tảng ở lớp dữ liệu.

## Critical Files · Tìm đúng nơi để sửa

| Khi lỗi nằm ở | Đọc trước | Kiểm tra liên quan |
|---|---|---|
| Khởi động, điều hướng, chủ đề, hồ sơ | [App shell](lib/app/app_shell.dart), [theme](lib/app/bunly_theme.dart), [learning](lib/features/learning/presentation/) | `app_shell_test.dart`, `personal_test.dart`, `stitch_ui_test.dart` |
| Đề xuất Hôm nay, tìm, lưu | [Chọn bài](lib/features/practice/domain/daily_lesson.dart), [kho](lib/features/grammar/presentation/grammar_screen.dart), [chi tiết](lib/features/grammar/presentation/grammar_detail_screen.dart) | `daily_lesson_test.dart`, `grammar_boundary_test.dart` |
| Gia sư chấm nhầm hoặc mất chặng | [Mẫu và biến thể](lib/features/practice/domain/tutor_units.dart), [luật và chuyển chặng](lib/features/practice/domain/tutor.dart), [lưu cục bộ](lib/features/practice/data/local_tutor.dart) | `tutor_test.dart`, `tutor_units_test.dart`, `tutor_privacy_test.dart` |
| Bàn viết, mic, ghi âm | [TutorScreen](lib/features/practice/presentation/tutor_screen.dart), [InkPad](lib/features/practice/presentation/ink_pad.dart), [Android Kotlin](android/app/src/main/kotlin/app/bunly/bunly/) | `tutor_screen_test.dart`, `voice_sign_test.dart`, thử lại trên máy |
| Đối đáp, vẽ, bảo tàng, quiz | [Nghiệp vụ luyện](lib/features/practice/domain/), [UI luyện](lib/features/practice/presentation/), [ngân hàng câu](assets/data/practice_questions.json) | `dialogue_recall_test.dart`, `ink_trip_test.dart`, `android_museum_flow_test.dart`, `practice_flow_test.dart` |
| Ảnh và gợi ý sửa chữ | [Vùng ảnh](lib/features/ocr/presentation/region_screen.dart), [CNN](lib/features/ocr/domain/glyph_model.dart), [xác nhận câu](lib/features/analysis/presentation/sentence_review_screen.dart) | `glyph_model_test.dart`, `ocr_region_test.dart`, `ocr_ai_practice_flow_test.dart`, [quy trình đo](documents/planning/bunly-tutor/12-OCR-MODEL.md) |
| Quyền riêng tư và kết nối | [Cấu hình](lib/app/config.dart), [providers](lib/app/providers.dart), [Web](tool/museum/) | `syncLearning=false`, phân tích remote và cầu USB là null. `localSpeechAvailableProvider=false` tắt mic dùng chung |

## Files Modified · Lịch sử để đọc diff

Từ mốc `30bf283`, đọc theo thứ tự nghiệp vụ. `4470bd5` chọn bài, `4bdcbdb` Web bảo tàng, `1f2317f` ví dụ và danh mục phát âm, `b7db59e` gia sư, `6564222` đánh giá, `7cd1fa4` CNN, `d0142a0` OCR, `aa8d1a4` đối đáp và nét, `40121fc` Android, `f2a34f1` tích hợp UI, `693e512` đóng gói, `5c4d39a` tài liệu gia sư, `eda8861` sửa build từ bản clone mới. Xem đầy đủ bằng `git log --reverse --oneline 30bf283..android-0.5.0-preview.1`. Dùng tag để tái hiện toàn bộ bản thử.

## Decisions Made · Giới hạn sản phẩm

- Không tải giọng, nét, ảnh hoặc câu trả lời của người học lên server. Không đưa dữ liệu riêng vào fixture, log hay tài liệu bàn giao. Hai script huấn luyện chỉ dùng phông cục bộ và dữ liệu sách công khai. Mô hình tự huấn luyện trong APK dùng để nhận chữ in.
- Demo dùng dữ liệu máy. Cấu hình connected có đường xác thực và tải kho riêng. Không tự bật đồng bộ lịch sử, outbox, phân tích cloud hoặc chuyển lượt Web. Hướng dẫn cũ về USB hay Supabase không phản ánh trạng thái mặc định hiện tại.
- Giữ ID mẫu, ID câu, phiên bản nội dung và liên kết lịch sử khi mở rộng dữ liệu. Không đổi đáp án cũ mà bỏ qua tác động đến lượt học trước.

## Assumptions Made · Chuẩn bị máy phát triển

Flutter đúng `.flutter-version` (3.35.7), JDK 17, Android SDK tương thích, Node 22 trở lên cho phần Web. Từ thư mục gốc, làm trên nhánh làm việc riêng của bạn. Để kiểm tra mốc release chính xác, clone theo tag. Khi bắt đầu phát triển, tách từ nhánh dev mới nhất sau khi đối chiếu thay đổi.

```powershell
git clone --branch android-0.5.0-preview.1 https://github.com/bunly-app/bunly.git
Set-Location bunly
flutter --version
flutter pub get --enforce-lockfile
flutter devices
flutter run --dart-define=APP_MODE=demo --dart-define=BUNLY_TUTOR_PREVIEW=true
```

Muốn dùng Vosk như bản release, chạy script chuẩn bị **trước khi build hoặc chạy Flutter**, rồi build lại. Script lấy gói Nhật từ Alpha Cephei khi thiếu và kiểm tra SHA-256. Nếu chỉ sửa Dart, có thể dùng Gõ trước. Mã chữ viết tay và nhận âm thanh cần Android để kiểm tra thật.

```powershell
# PowerShell, FLUTTER_ROOT và JAVA_HOME trỏ tới SDK đã cài.
./scripts/prepare-tutor-voice.ps1
./scripts/build-museum-a11.ps1 -PublicPreview
# Máy thiếu cache Gradle có thể thêm -ResolveAndroidDependencies.
Get-FileHash build/bunly-a11/app/outputs/apk/release/app-release.apk
```

## Potential Gotchas · Trước khi mở PR

- `flutter clean` xóa cả gói Vosk trong build. Chuẩn bị lại nếu cần. Bản release Flutter thông thường không bật 10 bài gia sư nếu thiếu cờ preview. Bản không có gói âm thanh vẫn có thể luyện bằng văn bản. Lần cài mới có thể cần tải thư viện và gói nét.
- Không cần thiết lập Supabase cho luồng ở đây. Không push tệp cấu hình cá nhân, keystore, ảnh riêng hoặc kho dữ liệu tải về. Không thay đổi schema để sửa UI. Chỉ khi đổi Drift mới cần tái tạo mã và duyệt diff.
- Chạy các lệnh sau. Nếu thay đổi liên quan hardware, ghi riêng model máy, Android, loại ABI, quyền mic và mạng. Giao diện mô phỏng không chứng minh được chất lượng nhận giọng.

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test test_connected tool/ocr tool/tutor
flutter analyze --no-pub
flutter test --no-pub
node --test tool/museum/server.test.mjs
dart tool/museum/check_cases.dart
git diff --check
# Chỉ sau thay đổi schema Drift hoặc nguồn sinh mã
dart run build_runner build --delete-conflicting-outputs
```

<a id="next"></a>
## Immediate Next Steps · Nhận việc từ đây

| Ưu tiên | Đầu việc | Tiêu chí tự kiểm tra trước khi giao |
|---|---|---|
| P0 · chạy thật | Cài đúng APK trên một máy thử tương thích. Làm demo, B2, B3, D2, D3, E3. Ghi sự khác nhau giữa lần đầu và lần mở lại | Có phiên bản, thiết bị, mã test, kết quả mong đợi và thực tế. Tách chưa thử khỏi lỗi thật |
| P0 · gia sư | Nhờ người biết tiếng Nhật duyệt 〜たい và 〜てもいい. Với từng đề tự lập, thêm ít nhất một cách nói đúng khác và một câu sai ý nhưng đúng đuôi | Test đỏ tái hiện trước khi sửa. Câu chưa chắc được phản hồi trung tính. Không cấp thành tích chỉ vì khớp đuôi |
| P0 · UX | Cho 5 người mới tự mở Học, không nhắc nút. Đo thời gian tới câu đầu tiên và hỏi “hôm nay bạn học gì, tiếp theo làm gì?” | Ghi điểm mắc của từng người, thử lại với một hành động chính. Mục tiêu đề xuất là 4/5 người trả lời được và bắt đầu trong 30 giây |
| P1 · OCR | Tập độc lập gồm 10 trang in hiện đại, 10 biển, 10 ảnh khó có quyền sử dụng. Chốt nhãn thủ công trước khi đo | Báo lỗi ký tự cả dòng, top 1/3 riêng cho một chữ, thời gian và số thao tác. Không dùng lại 4 ảnh demo làm tập mới |
| P1 · giọng và nét | Thử các lượt có đồng ý, so văn bản người nói định nói với STT, kiểm tra từ chối quyền và sửa cụm viết sai | Chỉ ghi số liệu tổng hợp. Đo độ trễ, tỉ lệ nhận đúng và số lần phải sửa trước khi đánh giá ngữ pháp |
| P2 · đóng gói | Kiểm tra ARM64 trên máy thật. Chọn nguồn âm thanh được phép phân phối, rồi mới bật nghe mẫu công khai | Kiểm tra từng ABI, tài nguyên, quyền sử dụng và cài đè. Không đưa dữ liệu cá nhân vào APK |

**Mẫu báo lỗi để dán vào issue**

```text
Mã luồng / phiên bản / thiết bị / ABI / Android
Điều kiện đầu (bài mới hay dở, mạng, đã có gói nét hay chưa)
Các bước bấm và câu mẫu công khai
Kỳ vọng
Thực tế và số lần tái hiện / số lần thử
Ảnh đã loại thông tin riêng, nếu cần
Phân loại (UI, thu âm, nhận chữ, đối chiếu, lưu tiến độ)
Tệp nghi ngờ và bài test bổ sung
```
