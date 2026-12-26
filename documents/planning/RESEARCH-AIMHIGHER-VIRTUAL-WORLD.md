# Từ ga tàu của Aimhigher đến một bài học 3D cho Bunly

**Nghiên cứu ngày 23/12/2026 · Đề xuất kỹ thuật, chưa triển khai.** Đối chiếu ba ảnh người dùng cung cấp, dòng canvas từ Chrome, trang công khai và mã Bunly. Mốc đối chiếu là `origin/dev` tại `9651e98` và bản làm việc `3d027b0`. Không có quyền truy cập mã nguồn nội bộ của Aimhigher. Công cụ điều khiển Chrome không kết nối được nên chưa đo trực tiếp FPS, bộ nhớ hoặc các yêu cầu mạng của cảnh đã đăng nhập.

**Quyết định đề xuất.** Dựng một sân ga có thể đi lại và một cuộc hội thoại với Cốm. Đo trên A11 trước khi sản xuất thêm cảnh. Mục tiêu là người học tự nói hoặc viết được điều mình muốn làm ở một nơi mới. Mọi bài vẫn có lối vào trực tiếp từ tab Học.

## 1. Aimhigher đã làm gì?

| Bằng chứng | Điều xác nhận được | Chưa kết luận được |
|---|---|---|
| [Trang Virtual World](https://aimhigher.vn/virtual-world) trả header `x-powered-by: Next.js`, tải tập lệnh `/_next/static/chunks/` và Turbopack | Phần web công khai dùng Next.js. Xem [header của Next.js](https://nextjs.org/docs/pages/api-reference/config/next-config-js/poweredByHeader). | Framework quản lý cảnh khi chơi, ngôn ngữ máy chủ, dịch vụ dữ liệu |
| Người dùng kiểm tra canvas đang chơi và thấy `data-engine="three.js r180"` | Cảnh dùng Three.js r180. [WebGLRenderer r180, dòng 338](https://github.com/mrdoob/three.js/blob/r180/src/renderers/WebGLRenderer.js#L338) gắn đúng thuộc tính này. Dấu hiệu mạnh của WebGL 2. | Chưa đo context thực. Không đủ để kết luận React Three Fiber, thư viện vật lý, Blender hay định dạng model. |
| Canvas có bộ đệm 440 × 956 và CSS 440 × 956 px tại thời điểm kiểm tra | Tỷ lệ giữa kích thước vẽ và kích thước CSS là 1 trên mẫu này, tức 420.640 pixel mỗi khung hình. | Chưa biết DPR thiết bị, cách đổi độ phân giải hay tốc độ khung hình. Không suy từ ảnh ngang sang cấu hình điện thoại. |
| Ảnh ngã tư | Camera sau lưng, chỉ dẫn bàn phím và chuột, nhiệm vụ có NPC, cấp độ, xu, tiến độ Tokyo 1/37. Có chế độ tự di chuyển và nút dừng. | Không đủ bằng chứng về thuật toán tìm đường, số bản đồ, số người cùng chơi hoặc multiplayer. |
| Ảnh quán mì | Một nhóm hiển thị câu trước và ba đáp án, nhóm kia giữ câu hiện tại của NPC. Có furigana, romaji, nghe, dịch và tra theo từ. | Chưa biết họ dùng thư viện tách từ nào, nội dung sinh lúc chạy hay soạn sẵn. |
| Ảnh cổng soát vé | Một điểm đến có bài mua vé N4 và quyền lên tàu riêng. Người học có thể làm bài tại ga trước khi mở vùng hồ. | Không thể suy ra cảnh mới được tải lúc nào. |
| [Aimhigher, chính sách riêng tư §5 và §7](https://aimhigher.vn/bao-mat) | Họ công bố rằng ở Virtual World, Cloudflare chép giọng để đối chiếu câu mẫu. Tự ghi rồi nghe lại là chế độ khác, xử lý trên thiết bị. | Không có bằng chứng cho thấy NPC Nhật tự sinh mọi câu bằng LLM, chấm từng âm vị, dùng Whisper cụ thể hay hội thoại âm thanh liên tục. Nhà cung cấp của mục luyện khác không mặc nhiên áp dụng ở đây. |

## 2. Thiết kế nào đáng học?

**Đường đi phục vụ bài học.** Trên ảnh, người học nhìn thấy tên địa điểm và mục tiêu trong lúc di chuyển. Khi đối thoại, phần cần đọc được ưu tiên. Vào ga, bảng tương tác gắn với dịch vụ của ga. Ba trạng thái này giảm số quyết định phải đưa ra cùng lúc.

**Câu trả lời có thể đúng ngữ pháp nhưng lạc đề.** Trong ảnh bữa trưa, NPC hỏi chọn mì nóng hay lạnh. Hai phương án nhiễu nói về tàu điện ngầm và chụp ảnh. Người học có thể đoán bằng từ khóa. Với Bunly, sau lượt làm quen nên cho hai phương án cùng chủ đề nhưng khác ý định hoặc thì. Ví dụ, phân biệt muốn đi, sẽ đi và đã đi. Sau đó ẩn lựa chọn để người học tự đặt một câu.

**Tiếng Nhật có nhiều lớp thông tin.** Nên lưu mỗi cụm với chữ gốc, cách đọc, nghĩa theo ngữ cảnh và vai trò ngữ pháp. Tách `富士山 / へ / 行き / たい / です`, hiển thị `ふじさん` và `い` đúng phần kanji, đọc trợ từ へ là *e*. Chạm `行きたい` để xem `行きます → 行きたいです`. Cho tắt romaji và chỉ mở nghĩa khi chạm. Web có [ruby](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/ruby). Flutter có thể dùng cụm widget trong Wrap để giữ chữ và cách đọc cùng dòng.

**Cảnh vật có tác dụng.** Ở Bunly, sau khi người học nói được điểm đến, Cốm quay về bảng giờ và làm sáng tuyến tương ứng. Khi họ chỉ muốn ôn nhanh, cho phép vào thẳng hội thoại. Không yêu cầu chạy bộ để mở lại bài cũ.

## 3. Dựng một phố nhỏ như thế nào?

Đây là phương án kỹ thuật của Bunly. Chỉ dùng tài sản tự tạo hoặc có giấy phép phù hợp. Không lấy nhân vật, địa hình, lời thoại hoặc tài nguyên của Aimhigher.

| Phần | Cách làm bản thử | Lý do |
|---|---|---|
| Cảnh | Vẽ sơ đồ mặt bằng theo mét trước. Một sân ga, quầy vé, quán ăn và vạch qua đường. Dùng khối đơn giản đặt tỉ lệ, rồi thay dần bằng mô-đun tường, mái, biển, cửa. | Kiểm tra vị trí và tầm đọc trước khi mất thời gian làm mỹ thuật. |
| Mỹ thuật | Tự dựng các bộ phận bằng Blender, xuất GLB, nạp bằng [GLTFLoader](https://threejs.org/docs/pages/GLTFLoader.html). Dùng chung vật liệu, gom biển và cửa sổ vào một ảnh texture. Tạo bóng tĩnh sẵn, dùng bóng đơn giản dưới chân. | Mặt tiền có thể biến đổi mà vẫn nhận ra cùng một khu phố. |
| Vật lặp | [InstancedMesh](https://threejs.org/docs/pages/InstancedMesh.html) cho cột, đèn, cây, ghế dùng chung hình và vật liệu. Chia theo cụm gần xa. Hoa rơi là hạt có giới hạn, tắt được. | Giảm số lệnh vẽ, tránh cho mọi vật chạy logic ở mỗi khung hình. |
| Người chơi | Một nhân vật có idle, đi bộ và chào qua [AnimationMixer](https://threejs.org/docs/pages/AnimationMixer.html). Hướng đi dựa trên camera. Góc quay có giới hạn và giữ khoảng cách khi gặp tường. | Để NPC và biển luôn trong tầm nhìn. |
| Tự đi | Đặt các điểm dừng ở vỉa hè, giao lộ, quầy vé. Nối cạnh đi được. Tìm đường ngắn trên đồ thị nhỏ, đi theo từng đoạn, chạm để dừng. Dùng cùng biên va chạm cho đi tay và tự đi. | Một phố ít ngã rẽ chưa cần hệ vật lý hoặc navmesh phức tạp. |
| Tương tác | [Raycaster](https://threejs.org/docs/pages/Raycaster.html) khi người học chạm vào vùng chọn rộng của NPC hoặc biển. Đủ gần, đúng phía và không có tường chắn mới hiện lời thoại. | Tránh bấm hụt và tương tác xuyên tường. |
| Giao diện | Trong lúc đi chỉ hiện một mục tiêu và nút đi nhanh. Khi nói chuyện, tạm ngưng điều hướng. Màn nhỏ hiện một tấm hội thoại dưới cùng, câu trước có thể mở rộng. Khi gõ, giữ nút gửi trên bàn phím. | Tránh hai hộp hội thoại che kín màn dọc. |
| Giọng và chữ viết | Android dùng Vosk theo lượt, cho sửa bản nhận rồi mới chấm. Digital Ink nối các cụm chữ vào cùng câu. Khi thiếu gói hoặc không hỗ trợ, vẫn gõ được. | Giữ âm thanh, nét bút và câu học trên máy. Nhận sai âm thanh không được tính là sai ngữ pháp. |

Biển ảo dùng văn bản gắn sẵn vào đối tượng để tra nghĩa chính xác. Chỉ dùng OCR khi người học chủ động chọn ảnh thật. Một nhiệm vụ mở rộng có thể yêu cầu tìm chữ 駅 ở đời thực rồi quay lại ga của Cốm.

## 4. Nối với Bunly mà không chấm nhầm

**Điểm dễ sai nhất nằm ngay trong code hiện tại.** [Dialogue.trip](../../lib/features/practice/domain/dialogue.dart) hỏi người học đi đâu và chấm theo câu mẫu. [CheckTai](../../lib/features/practice/domain/tutor.dart) ở nhà ga kiểm tra mong muốn. Nếu chỉ nối theo địa điểm, một câu đáp đúng ý có thể bị bác bỏ.

Đã chạy thử bằng Dart 3.9.2, bảy câu nhập tay, không dùng mic hoặc Cloud. Hai tệp trên và `scene_session.dart` không khác giữa hai mốc Git đã ghi. Đây là kiểm tra logic, chưa chạy trên A11.

| Câu nhập | Lượt đầu của Dialogue.trip | CheckTai ở station |
|---|---|---|
| 富士山へ行きます。 | Chấp nhận | Thiếu mẫu chỉ mong muốn |
| 富士山へ行きたいです。 | Không khớp | Đạt |
| 富士山に行きたいです。 | Không khớp | Đạt |
| 富士山へ行きますたいです。 | Không khớp | Sai cách nối ます và たい |
| うどんを食べたいです。 | Không khớp | Đúng cấu trúc, lệch tình huống |
| 山梨に行きたいです。 | Không khớp | Chưa nhận ra địa danh hợp lệ |
| 富士山に行きたくないです。 | Không khớp | Phủ định mong muốn |

**Quy tắc nối.** Mỗi lượt có một `promptId`, mục tiêu giao tiếp, `grammarId`, bộ chấm và tiêu chí qua bài. Cảnh chỉ cung cấp địa điểm. Với câu ngoài phạm vi bộ chấm, giữ nguyên nội dung và báo chưa đánh giá được. Ưu tiên mở rộng danh sách địa danh và kiểm tra biến thể bằng người duyệt.

### Một chuyến đi có thể chạy thử

1. **Học → 〜たい → Đi cùng Cốm.** Ở sân ga, Cốm hỏi kế hoạch cuối tuần. Dùng `weekend` làm lượt hướng dẫn. Có thể nghe, chọn câu và xem cách đổi đuôi. Chọn đáp án không đủ để công nhận thành thạo.
2. **Quầy ăn.** Người học tự nêu món muốn ăn. Nếu làm đúng không cần mẫu, ghi nhận đã vận dụng và cho kết thúc. Nếu xem mẫu rồi trả lời đúng, mời sang quầy vé để thử một câu mới.
3. **Quầy vé.** Cốm hỏi `どこへ行きたいですか。` Khi người học nhập `富士山へ行きますたいです`, chỉ tô `ます` và nhắc bỏ phần này trước `たい`. Cho sửa tại chỗ. Nếu đã cần gợi ý, chuyển sang cửa hàng khi trả lời đúng. Nếu người học đã đạt từ quầy ăn, ga là bài tự chọn.
4. **Cửa hàng.** Hỏi người học muốn mua gì. Nếu chưa tự làm được, cho lưu và học tiếp sau. Tránh buộc đi vòng lặp.

[TutorLesson.advance](../../lib/features/practice/domain/tutor.dart) hiện chuyển từ `weekend` sang `cafe`. Kết quả thử cho thấy `cafe` có trợ giúp chuyển tới `station`, còn tự làm đúng chuyển tới `complete`. Không ép đi đủ địa điểm. Khi xem mẫu, gọi `markHelp` trước khi hiển thị. Không cho thoát rồi mở lại để mất cờ trợ giúp. Tiến độ đi đến ga tách khỏi tiến độ ngữ pháp.

## 5. Kiến trúc thử nghiệm cho Android và Web

Đề xuất thử **Three.js + TypeScript cho phần cảnh, Flutter/Dart cho nghiệp vụ**. Giữ ứng dụng Bunly hiện tại. Không cần chuyển sang Next.js chỉ vì trang tham khảo dùng nó.

- **Android** thử một màn WebView nội bộ với [WebViewAssetLoader](https://developer.android.com/develop/ui/views/layout/webapps/load-local-content). Đóng gói thư viện, font và model trong bản thử để không cần CDN. Cân nhắc [chi phí Platform Views](https://docs.flutter.dev/platform-integration/android/platform-views). Khi nhập câu, tạm dừng vòng vẽ và dùng màn Flutter riêng nếu bàn phím hoặc lớp phủ gây giật.
- **Web** thử cùng cảnh qua [HtmlElementView](https://docs.flutter.dev/platform-integration/web/web-content-in-flutter) khi có cấu hình Web chính thức. Nhánh dev được rà chưa có thư mục web. Bản preview cục bộ trước đây cần cấu hình Drift riêng, chưa thể coi là bản Web phát hành được.
- **Dart** giữ [kho bài](../../lib/features/practice/domain/tutor_units.dart), [lưu tiến độ](../../lib/features/practice/data/local_tutor.dart), [nhập câu](../../lib/features/practice/presentation/tutor_screen.dart) và [nối phụ thuộc](../../lib/app/providers.dart). Kiểm tra cờ `BUNLY_TUTOR_PREVIEW` và người học hiện tại trong [main.dart](../../lib/main.dart) trước khi mở bài. Nếu thiếu điều kiện, trở lại bài học thông thường.
- **Giao tiếp giữa hai phần** chỉ truyền sự kiện đã kiểm tra. [Hướng dẫn Android](https://developer.android.com/develop/ui/views/layout/webapps/native-api-access-jsbridge) giải thích cách giới hạn nguồn gửi. Chỉ cho phép nội dung nội bộ, kiểm tra phiên, tên sự kiện và mã điểm đến. Không cho JavaScript tự công nhận qua bài hay yêu cầu bật mic.

| Hướng | Sự kiện đề xuất | Xử lý |
|---|---|---|
| Dart → cảnh | `openScene(sessionId, sceneId, targetId)` | Nạp cảnh tương ứng với điểm dừng |
| Cảnh → Dart | `sceneReady(sessionId)`, `interact(sessionId, targetId)` | Kiểm tra điểm tương tác và tìm câu hỏi đang chờ |
| Dart → cảnh | `pauseInput`, `playReaction`, `resumeInput` | Khóa di chuyển khi nhập, phản hồi bằng hoạt cảnh |
| Cảnh → Dart | `sceneUnavailable(reason)` | Mở cùng câu hỏi trong Flutter, giữ tiến độ |

Không lưu tọa độ mỗi khung hình. Chỉ lưu mã điểm dừng khi cần. Dùng mã lượt để bỏ qua thao tác gửi trùng. Không gửi giọng, ảnh, bản dịch, token đăng nhập hoặc câu trả lời sang mã cảnh. Không cần bật Gemini hay đồng bộ Supabase cho bản thử.

## 6. Làm gì trước khi đầu tư cả bản đồ?

| Bước | Sản phẩm cần xem được | Điều kiện tiếp tục |
|---|---|---|
| 1 · Cảnh thô | Sân ga, quầy vé, Cốm, đi tay, tự đi, dừng. Không tải tài nguyên mạng. | A11 mở được khi ngoại tuyến, đi và chạm được. Khi WebGL 2 không khả dụng vẫn vào được bài. |
| 2 · Một bài thật | Câu hỏi đi đúng bộ chấm, có sửa lỗi, lưu và trở lại. | Kiểm tra bảy câu trên, giữ cờ trợ giúp khi thoát, không cộng kết quả hai lần. |
| 3 · Hiệu năng | Đo mở lạnh, đi một vòng, trò chuyện, mở bàn phím, thu theo lượt nếu người dùng cho phép, đóng và mở cảnh năm lần. | Mục tiêu thử trên A11 là khung hình p95 ≤ 33,3 ms khi đi trong 60 giây, vào cảnh ≤ 5 giây và không tăng bộ nhớ liên tục qua năm lần. Đây là chỉ tiêu đề xuất. |
| 4 · Giá trị học | So cùng bài với và không có cảnh trên hai nhóm thứ tự đảo nhau. | Ghi thời gian đến câu đầu tiên, số người tự đặt được câu ở bối cảnh mới, số lần cần mẫu và tỷ lệ tự quay lại hôm sau. |

Nếu máy yếu, hạ độ phân giải, tắt bóng động, bớt nhân vật và giới hạn vật trang trí trước. Nếu vẫn giật, dùng ảnh nền tự dựng với điểm chạm trong Flutter. Nếu người học chỉ thích đi dạo mà ít đặt câu, rút ngắn đường đi và cho NPC bắt chuyện sớm.

### Cần thêm bằng chứng nào từ Aimhigher?

Nếu có dịp quan sát tiếp bằng [Chrome DevTools Network](https://developer.chrome.com/docs/devtools/network/reference/), chỉ ghi loại tài nguyên, kích thước và thời điểm tải khi đổi vùng hoặc mở đối thoại. Tìm GLB, glTF, KTX2, âm thanh, ảnh và dữ liệu lời thoại. Không thấy đuôi tệp chưa chứng minh mọi thứ được dựng bằng code. Không cần cookie, nội dung cá nhân, bản ghi mạng HAR hoặc sao chép tài sản. Không cần mua gói để kiểm tra phần công khai.
