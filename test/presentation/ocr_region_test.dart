import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:bunly/features/ocr/data/mlkit_ocr_repository.dart';
import 'package:bunly/features/ocr/domain/ocr_draft.dart';
import 'package:bunly/features/ocr/presentation/region_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class _Picker extends Fake implements ImagePicker {
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile.fromData(Uint8List.fromList([1, 2, 3]));
}

void main() {
  test(
    'voice marks, half-width signs and quotes keep intended sentence boundaries',
    () {
      expect(normalizeOcrText('ｽｰﾊﾟｰ ﾊﾞｽ ﾁｹｯﾄ｡'), 'スーパーバスチケット。');
      expect(normalizeOcrText('ｶ ﾞｲﾄﾞ ｳﾞｨﾗ｡'), 'ガイドヴィラ。');
      expect(normalizeOcrText('か\u3099っこうへ 行 き ま す｡'), 'がっこうへ行きます。');
      expect(
        JapaneseOcrPostProcessor.splitSentences(
          normalizeOcrText('｢出発！｣次の駅です。'),
        ),
        ['「出発！」', '次の駅です。'],
      );
      expect(normalizeOcrText('Bus Stop  Ａ１２'), 'Bus Stop A12');
    },
  );
  test(
    'cancel never recognizes original, chosen region is removed after success and error',
    () async {
      final files = <File>[];
      var fail = false;
      final scan = ScanJapaneseText(
        MlKitOcrRepository(
          picker: _Picker(),
          recognizeImage: (path) async {
            final file = File(path);
            files.add(file);
            expect(await file.readAsBytes(), [8, 9]);
            if (fail) throw const FormatException();
            return RecognizedText(text: 'ﾊﾞｽ｡', blocks: []);
          },
        ),
      );
      expect(await scan(OcrSource.gallery, select: (_) async => null), isNull);
      expect(files, isEmpty);
      final draft = await scan(
        OcrSource.camera,
        select: (bytes) async {
          expect(bytes, [1, 2, 3]);
          return Uint8List.fromList([8, 9]);
        },
      );
      expect(draft!.text, 'バス。');
      expect(draft.rawText, 'ﾊﾞｽ｡');
      fail = true;
      await expectLater(
        scan.fromBytes(Uint8List.fromList([8, 9])),
        throwsA(isA<OcrException>()),
      );
      expect(files.length, 2);
      for (final file in files) {
        expect(file.parent.existsSync(), false);
      }
    },
  );
  testWidgets(
    'sample image can be cropped, contrasted and kept within pixel bounds',
    (t) async {
      await t.runAsync(() async {
        final png = await sampleSign();
        final codec = await ui.instantiateImageCodec(png);
        final original = (await codec.getNextFrame()).image;
        codec.dispose();
        final part = await renderRegion(
          original,
          const Rect.fromLTWH(.1, .1, .3, .4),
          contrast: true,
        );
        final c = await ui.instantiateImageCodec(part);
        final img = (await c.getNextFrame()).image;
        expect(img.width, 1012);
        expect(img.height, 549);
        await expectLater(
          renderRegion(original, Rect.zero, contrast: false),
          throwsFormatException,
        );
        original.dispose();
        c.dispose();
        img.dispose();
      });
      expect(t.takeException(), isNull);
    },
  );
}
