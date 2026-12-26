# Bunly · Mô hình gợi ý sửa một chữ in Nhật

Khi kết quả quét có một ký tự sai, chọn ký tự trong ô câu, dùng **Sửa một chữ từ ảnh vừa quét**, khoanh sát chữ in rồi chọn một trong các gợi ý. Không chọn nếu cả ba đều sai. Có thể quay lại sửa bằng bàn phím. Mô hình không tự ghi đè câu. Nếu không bôi đen, lựa chọn sẽ chèn ở con trỏ.

ML Kit nhận dòng chữ từ ảnh. CNN của Bunly phân loại **một** vùng chữ in do người học khoanh. ML Kit Digital Ink nhận chuỗi nét do tay vẽ trong gia sư. Ba đường này có đầu vào và thước đo riêng. Suy luận chạy tại thiết bị. Huấn luyện trên máy phát triển chỉ dùng dữ liệu công khai và chữ kết xuất bằng phông cục bộ.

## Nguồn và quy trình

- [National Diet Library, Japan, FY2021](https://lab.ndl.go.jp/data_set/ocr/r3_morpho/) và [kho dữ liệu gốc](https://github.com/ndl-lab/pdmocrdataset-part2). [nagohachi đã cắt ảnh thành dòng](https://huggingface.co/datasets/nagohachi/NDL_pdm-ocr-part2_cropped/tree/92cf4bfb0f3921588d137b4471eebbc8ff0871c1), đánh dấu [Public Domain Mark 1.0](https://creativecommons.org/publicdomain/mark/1.0/). Ghi rõ xuất xứ khi chia sẻ. Bunly tự tách chữ, lọc mẫu, chuẩn hóa và học trọng số. Thư viện Quốc hội Nhật Bản không tạo hay bảo chứng mô hình này.
- Lấy 64 MiB đầu mỗi phần 0–3, tổng 256 MiB, kiểm tra SHA-256 trước khi đọc. Đọc từng cặp JPG và TXT hoàn chỉnh trong TAR. Không giải nén ra cây mã nguồn. Chấp nhận dòng có kích thước và độ tương phản phù hợp, ước lượng vị trí cắt theo số ký tự và khoảng trắng. Loại trùng theo mã sách giữa các phần và theo băm điểm ảnh. Nhãn tự tách còn có thể sai, nhất là dấu nhỏ và chữ chạm nhau.
- Bộ 462 ký tự cố định trong [glyph_vocab.txt](../../../tool/ocr/glyph_vocab.txt). Phần 0 có 2.224 mẫu dùng thử ban đầu. CNN học từ phần 1 và 2 gồm 9.668 mẫu của 111 sách, cộng chữ Noto Sans JP ở năm độ đậm. Mỗi bước gồm 192 ảnh tổng hợp và 64 ảnh scan. Seed 31227, AdamW 2.400 bước, ba lớp tích chập 16/32/48 kênh và hai lần giảm kích thước. Ảnh vào 24 × 24, 462 đầu ra. Tập tổng hợp kiểm tra riêng dùng Noto Serif JP.
- Phần 3 gồm 9.225 mẫu của 52 sách khác, phủ 324/462 lớp. Tất cả mẫu thuộc bảng chữ đã biết. Đây là phép đo trên chữ tách sẵn. Ảnh thật có bóng, góc xiên, nền phức tạp, chữ ngoài bảng hoặc nhiều chữ cùng vùng có thể cho đề xuất sai. Chưa có cơ chế khẳng định một chữ nằm ngoài bảng.

## Đo cùng 9.225 mẫu

| Phiên bản | Đúng đầu tiên | Có trong 3 gợi ý |
|---|---:|---:|
| Mạng kết nối đầy đủ, chữ tổng hợp | 5.305 (57,51%) | 6.832 (74,06%) |
| Mạng kết nối đầy đủ, thêm phần 2 | 7.059 (76,52%) | 8.024 (86,98%) |
| CNN, thêm phần 1 và 2, PyTorch | 7.389 (80,10%) | 8.503 (92,17%) |
| CNN, Dart trên máy phát triển, gồm tiền xử lý | 7.317 (79,32%) | 8.428 (91,36%) |

[Chỉ số PyTorch](../../../tool/ocr/bunly-glyph-metrics.json) ghi kết quả scan trong `test_crops`. Các trường trên cùng đo chữ tổng hợp. So sánh mạng đầu với CNN thay đổi cả dữ liệu lẫn kiến trúc. Bản Dart thêm viền trắng 4 px quanh ảnh xám 32 × 32 rồi gọi hàm tiền xử lý của ứng dụng. Đã xem kết quả phần 3 khi sửa cách thu nhỏ theo diện tích, từ 6.847 lên 7.317 đúng đầu tiên. Kết quả độc lập ở dưới cho thấy mô hình còn yếu. Không dùng tỷ lệ này làm độ chính xác camera, nhận cả dòng, chữ viết tay hay độ tự tin từng gợi ý.

## Kiểm tra độc lập sau khi chốt mô hình

Lấy thêm 64 MiB kế tiếp của tệp 0 sau khi đóng gói model. Tùy chọn `--audit` đọc từ phần đầu TAR hợp lệ tại byte 34.816 trong đoạn mới, kiểm tra băm và loại sách, ảnh trùng với bốn phần trước. Sáu tệp dữ liệu chuẩn trước đó giữ nguyên SHA-256. Tập mới có 49 sách khác, 261 lớp và 2.094 chữ. Không huấn luyện lại hoặc thay đổi cách đọc ảnh theo tập này.

**Dart đúng 884/2.094 ở vị trí đầu (42,22%) và 1.147/2.094 trong ba gợi ý (54,78%).** Ở cả hai tập, không có trường hợp từ chối dự đoán. Một chẩn đoán sau phép đo là chia ảnh theo mức mực trung bình dưới 55/255. Ở tập mới có 1.125/2.094 ảnh ít mực, trong đó đúng đầu 364/1.125, còn lại đúng 520/969. Ở tập trước, chỉ có 476/9.225 ảnh ít mực, đúng đầu 375/476, còn lại đúng 6.942/8.749. Chênh lệch xuất hiện ở cả hai nhóm. Chưa đủ bằng chứng quy cho nét mảnh hay nhãn tách sai. Cần kiểm tra nhãn bằng mắt và bổ sung mẫu chữ hiện đại có nhãn riêng. Giữ chức năng ở mức gợi ý, không chấm điểm theo nó.

## Tái lập từ thư mục gốc

Máy đã chạy có PyTorch 2.5.1+cu121, NumPy 2.4.4, Pillow 12.3.0, requests 2.34.2 và hai phông NotoSansJP-VF.ttf, NotoSerifJP-VF.ttf ở C:/Windows/Fonts. Bước đầu dùng mạng nếu thiếu dữ liệu. Các lệnh sau chạy cục bộ. Chạy theo thứ tự vì bước cuối đọc hai mốc so sánh. GPU khác có thể cho trọng số khác.

```powershell
python tool/ocr/prepare_ndl.py --audit
python tool/ocr/train_glyph.py
python tool/ocr/train_glyph.py --with-ndl
python tool/ocr/train_glyph.py --with-ndl --cnn
Get-FileHash build/tutor/glyph/cnn.bin
Get-FileHash assets/ocr/bunly-glyph.bin
dart compile exe tool/ocr/check_glyph.dart -o build/tutor/glyph/check.exe
& ./build/tutor/glyph/check.exe
& ./build/tutor/glyph/check.exe --audit
flutter test --no-pub test/domain/glyph_model_test.dart test/presentation/ocr_ai_practice_flow_test.dart
```

Đầu ra huấn luyện nằm ở `build/tutor/glyph`. Lệnh đo Dart đọc model đã tích hợp tại `assets/ocr/bunly-glyph.bin`, 3.271.740 byte, SHA-256 `46c92929081e5b0ed4ae6abee53bb6cb5665bf7a319f4cbd65e991d59072cee7`. Khi thay model, duyệt rồi cập nhật đồng bộ cnn.bin, cnn.json và probe.json vào tài nguyên, tệp chỉ số và test/fixtures/glyph_probe.json. Đo lại và kiểm tra tám đầu vào đối chiếu trước khi đóng gói. Không đưa bộ ảnh tải về vào APK.

## Đánh giá tiếp trên Android

Dành riêng bộ ảnh công khai chưa dùng, tối thiểu 10 trang sách, 10 biển thông báo, 10 ảnh góc nghiêng hoặc thiếu sáng. Ghi câu chuẩn bằng tay, đo khoảng cách chỉnh sửa ký tự chia cho số ký tự chuẩn trước và sau sửa, số lần chạm, thời gian và số lần không có gợi ý đúng. Tách lỗi xác định vùng khỏi lỗi phân loại. Không dùng ảnh cá nhân, không ghi log câu học, không tự mở mic.
