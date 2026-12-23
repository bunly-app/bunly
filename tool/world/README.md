# Bunly World · Harumachi

Nhánh `codex/bunly-world` dựa trên `origin/dev` tại `0c3b1b3`. Cảnh Three.js chạy bằng tệp cục bộ của ứng dụng Android. Hình học, nhân vật và bảng hiệu được dựng trong `src/ramen.ts` và `src/town.ts`. Giấy phép Three.js đi cùng gói build.

| Địa điểm | Người trò chuyện | Việc cần làm |
| --- | --- | --- |
| Quán mì | Sumi, Haru | Gọi món với 〜たい, kể món đang ăn với 〜ている |
| Nhà ga | Nao, Toma | Chọn nơi muốn đi, kể trải nghiệm đi Shinkansen |
| Nhà Cốm | Hana | Nói trình tự chuẩn bị bữa cơm |
| Cửa hàng | Kenta, Mio | Nói món muốn mua, hỏi giá |
| Thư viện | Rin, Jun | Xin phép dùng máy tính, nhờ đọc sách |
| Đền nhỏ | Yui | Nhắc bạn không chụp ảnh |
| Quảng trường | Aoi, Ren | Đề nghị nghỉ, kể dự định, xem hoa sau khi đạt bài vận dụng |

## Chạy thử

Dùng Flutter 3.35.7 và Node theo dự án, JDK 17. Chạy các lệnh từ thư mục gốc khi đã có phụ thuộc. Dùng `npm ci` trên checkout mới.

```powershell
npm run world:test
npm run world:build
flutter build apk --debug --dart-define-from-file=config/demo.example.json --dart-define=BUNLY_WORLD_PREVIEW=true
```

Bản A11 cần bộ công cụ của dự án, biến FLUTTER_ROOT, JAVA_HOME, bộ nhớ đệm Gradle và gói Vosk đã chuẩn bị theo `scripts/prepare-tutor-voice.ps1`. Bản này dùng khóa thử nghiệm và chế độ demo. Chỉ thêm `-ResolveAndroidDependencies` khi cần tải thư viện Android còn thiếu.

```powershell
./scripts/build-museum-a11.ps1 -PublicPreview -World
python tool/world/check_apk.py build/bunly-a11/app/outputs/apk/release/app-release.apk
```

Cờ World mặc định tắt. Bản release cần cả `BUNLY_TUTOR_PREVIEW=true` và `BUNLY_WORLD_PREVIEW=true`. Script A11 đã truyền cả hai khi chọn World. Không bật quyền từ xa và không tạo gói ứng dụng thứ hai. Khi chữ ký khác với app đã cài, dừng để bảo toàn dữ liệu.

## Thử riêng trên A11

Chạy `./scripts/build-museum-a11.ps1 -PublicPreview -World -WorldCheck` rồi sao lưu APK thử riêng trước khi build bản thường. Kiểm tra chữ ký và mã gói trước khi cài đè bằng `adb -s <serial> install -r <apk>`. Không gỡ ứng dụng. Chỉ nhập câu mẫu khi thấy dải TEST. Chế độ này dùng cơ sở dữ liệu Drift `bunly_world_check`, giữ lại giữa các lần chạy và từ chối connected. Đây vẫn là cùng ứng dụng, các tùy chọn ngoài Drift có thể được dùng chung. Không phát hành bản TEST.

Kết thúc bằng bản `-PublicPreview -World` bỏ cờ `-WorldCheck`. Kiểm tra dải TEST biến mất, bài đang học và Sổ phố khớp trạng thái trước thử. Xem [biên bản A11](A11.md).

## Hội thoại ba lựa chọn trên A11

Trong bản riêng cho máy thử, dùng Windows SAPI tiếng Nhật và FFmpeg có sẵn để kết xuất 85 câu cố định. Không ghi giọng của người dùng. Tạo lại sau khi sửa lời thoại, thứ tự phương án trong dữ liệu hoặc câu mẫu của gia sư.

```powershell
./scripts/prepare-world-voice.ps1
./scripts/build-museum-a11.ps1 -World
```

Các tệp MP3 cục bộ bị bỏ qua bởi Git. Bản -PublicPreview loại bỏ âm thanh máy phát triển. Không dùng bản riêng để phát hành. Bản thiếu tệp vẫn cho chọn đáp án.

1. Mở hội thoại và nghe câu hỏi. Có ba đáp án được xáo thứ tự một lần khi mở. Chạm loa để nghe riêng, chạm chữ để chọn. Đóng hội thoại hoặc chuyển nền phải dừng đọc.
2. Chọn sai, kiểm tra gợi ý và thử lại. Chọn đúng, nghe NPC đáp và xem câu vừa chọn. Kiểm tra Sổ phố ghi cuộc gặp. Lượt chọn có trợ giúp nên không tự chứng nhận vận dụng.
3. Từ Học tiếp với Cốm tự đặt câu ở tình huống mới. Sau khi đạt, trở lại quảng trường xem Lễ hội hoa. Romaji vẫn dùng được ở phần tự đặt câu trong Học.
4. Đo trên A11 năm lần mở, mục tiêu mỗi lần ≤ 5 giây. Đi 60 giây, mục tiêu p95 ≤ 33,3 ms. Ghi bộ nhớ ứng dụng và WebView, nhiệt độ và phản ứng khi mất WebGL.

## Đọc số đo Android

Với bản thử có bộ đo, chọn đúng thiết bị rồi chạy `adb -s <serial> logcat -d -v epoch -s BunlyWorld:I "*:S"`. Đối chiếu theo PID và giờ của lần mở đang kiểm tra. Không cần xóa nhật ký điện thoại.

- `sceneMs` đo từ khi tạo WebView tới khi nhận được tín hiệu sau lệnh vẽ đầu tiên. Đo thêm từ lúc chạm tab nếu cần đánh giá toàn bộ thời gian vào phố.
- `walk60` báo số khoảng khung hình, p95 và khoảng lâu nhất sau 60 giây di chuyển tích lũy trong cùng cảnh. Đổi hướng trước khi chạm ranh giới. Đứng yên, bị chặn, vào hội thoại hay để ứng dụng ở nền đều dừng đếm. Đóng cảnh tạo lại bộ đo.
- Đây là khoảng giữa các lần gọi `requestAnimationFrame` của WebView. Chỉ số này khác số khung hình Flutter hoặc số khung hình thực sự hiển thị. Chỉ ghi số đo tổng hợp, không ghi câu trả lời.


## Thử thị trấn

- Mở **Đi đến**, chọn nơi muốn tới. Chạm **Dừng** hoặc điều khiển joystick để hủy. Chạm cư dân hoặc dùng nút hành động. Nút giờ ở cuối danh sách chuyển thêm 6 giờ mỗi lần rồi trở lại giờ máy, chỉ trong phiên hiện tại.
- Sau lần thực hành đầu tiên ở quán, chọn Học tiếp với Cốm và tự gõ một câu mới với 〜たい ở đề nhà ga. Khi chấm đúng ở lượt độc lập chưa xem gợi ý, quay lại quảng trường chọn **Lễ hội hoa**. Nếu đang ở một bài khác, xem bước tiếp theo ở Học. Việc đạt bài ở Học cũng mở sự kiện.
- Chọn Haru ở quán để thử 〜ている. Bấm **Học tiếp với Cốm** để tiếp tục đúng mẫu này. Kiểm tra bài của Sumi còn nguyên. Đổi tài khoản và kiểm tra tách tiến độ.
- Mở bài phù hợp từ Học, thử lối tắt vào World. Khi không có WebGL, chọn địa điểm và cư dân trong danh sách thay thế.
- Chạy `node tool/world/preview.mjs` sau khi build để tạo `build/Harumachi-3D.html`. Bản này dùng thử điều khiển, giờ và góc nhìn. Phần chấm và lưu nằm ở Flutter. Bản đồ 2D ở `/map.html` của `npm run world:dev` dùng cùng mạng đường.
- Chạy `python tool/world/check_scene.py` khi đã có Playwright và Chromium. Có thể đặt WORLD_CHROMIUM đến tệp thực thi có sẵn. Kịch bản chỉ phục vụ gói đã build ở loopback, mô phỏng lệnh Android và chụp cảnh vào build. Xem từng ảnh để đánh giá che khuất.

## Ranh giới và bàn giao

- `TownStop` ánh xạ cư dân vào kho đề TutorUnit. Tên stage trong TutorStage là vị trí của đề trong bài. Chỉ công nhận khi đề khớp với điểm dừng chưa được trợ giúp và người học trả lời đúng. Dữ liệu tiến độ dùng chung TutorLesson, tách theo hồ sơ và chế độ. Không ghi câu trả lời vào bản ghi tiến độ.
- `WorldFactory.kt` kiểm tra nguồn, phiên, thứ tự và danh sách địa điểm. Cảnh gửi mã địa điểm và yêu cầu gặp người thứ nhất hoặc thứ hai. Flutter chọn đề, chấm, ghi, mở sự kiện. Không truyền câu học qua JavaScript. Android dưới API 26 hoặc thiếu WebView thích hợp dùng giao diện dự phòng.
- Xem [lần đo A11](A11.md) cho quán mì và thị trấn với Sổ phố. Chưa xác nhận connected. Tô mì dùng chung cho các món. Đổi giờ cũng đổi gợi ý hoạt động. Các bài chính luôn truy cập được. Không dùng bản demo làm bằng chứng kiểm thử connected.

## Nhịp sinh hoạt

Giờ máy được đọc cục bộ. Từ Đi đến, bấm dòng giờ để cộng 6 giờ, tối đa 18 giờ rồi quay lại giờ thực. Chuyển giờ không ghi tiến độ. Các tình huống bổ sung dùng cùng bộ chấm với Học.

| Giờ mô phỏng | Gặp ai | Hoạt động |
| --- | --- | --- |
| 05–10 | Hana ở nhà | Ăn sáng |
| 08–17 | Rin tại thư viện | Tự học |
| 18–04 | Hana ở nhà | Kể việc làm sau bữa tối |
| 18–04 | Sumi ở quán mì | Khuyên bạn tránh đồ ngọt vào ban đêm |

Kiểm tra bằng cách đổi giờ tại cùng địa điểm và quay lại sau khi đưa ứng dụng về nền. Giờ mô phỏng chỉ tồn tại trong phiên World. Câu trả lời trong hộp thoại đang mở phải giữ nguyên khi qua mốc giờ. Có thể vào thẳng đề tương ứng từ Học để luyện ngoài giờ.

## Sổ phố và mối quan hệ

Chạm Sổ phố ở góc trái. Mỗi hành trình gợi ý người tiếp theo. Chạm dòng gợi ý để tự đi tới nơi, hoặc mở ngay cuộc trò chuyện nếu đang ở đó. Mở Xem các cuộc gặp để tự chọn thứ tự. Mỗi lần trả lời đúng tính một cuộc gặp với người nói, kể cả bài có trợ giúp. Dấu hoàn thành ngữ pháp và lễ hội vẫn yêu cầu lượt vận dụng độc lập. Kỷ niệm hiện trong Sổ phố khi đã gặp đủ người của một hành trình.

| Hành trình | Thứ tự gợi ý | Kỷ niệm |
| --- | --- | --- |
| Chuyến tàu đầu tiên | Sumi → Nao → Toma | Vé tàu mùa xuân |
| Bữa trưa cùng bạn | Hana → Kenta → Mio → Haru | Khăn gói cơm |
| Dạo phố cuối tuần | Ren → Rin → Jun → Yui → Aoi | Thẻ thư viện |

Mỗi cư dân có ba mức sau khi gặp. Một ngày là Đã gặp, hai ngày là Quen mặt, ba ngày là Bạn thân. Đếm ngày lịch trên thiết bị, gộp các đề của cùng cư dân. Không dùng giờ giả lập. LocalJournal chỉ lưu mã tình huống và tối đa ba ngày cho mỗi tình huống trong local_harumachi_v1. Ghi cùng giao dịch với bài học, tách hồ sơ và chế độ. Không tải lên máy chủ. Các lượt trước khi có Sổ phố thiếu mã cư dân nên không tự suy ra cuộc gặp.

Kiểm thử với hồ sơ thử riêng. Đóng và mở ứng dụng sau khi gặp Sumi, kiểm tra gợi ý Nao và số lượt 1/3. Chọn Nao, bấm Dừng giữa đường, tự đi tiếp, chọn câu phù hợp ở ga. Gặp Toma và kiểm tra kỷ niệm. Mở lại Sổ phố, đổi giờ mô phỏng và làm lại cùng ngày, kiểm tra quan hệ không tăng. Đổi hồ sơ và kiểm tra không đọc được sổ của người trước.
