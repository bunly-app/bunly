import 'dart:io';
import 'dart:ui' as ui;

import 'package:bunly/features/ocr/data/mlkit_ocr_repository.dart';
import 'package:bunly/features/ocr/domain/ocr_draft.dart';
import 'package:bunly/features/ocr/presentation/region_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Android only. Local, synthetic print tests never open the user's gallery.
/// This checks the actual bundled recognizer, not a mocked transcript.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'ML Kit reads each selected line of the museum sign on Android',
    (tester) async {
      final repo = MlKitOcrRepository();
      addTearDown(repo.dispose);
      final scan = ScanJapaneseText(repo);
      final sign = await sampleSign();
      final codec = await ui.instantiateImageCodec(sign);
      addTearDown(codec.dispose);
      final image = (await codec.getNextFrame()).image;
      addTearDown(image.dispose);
      const lines = ['写真を撮ってもいいです', 'フラッシュは使えません'];
      for (final (i, expected) in lines.indexed) {
        for (final contrast in [false, true]) {
          final bytes = await renderRegion(
            image,
            Rect.fromLTWH(.03, i == 0 ? 0.05 : 0.485, .94, .43),
            contrast: contrast,
          );
          final draft = await scan.fromBytes(bytes);
          expect(draft, isNotNull);
          final reading = draft!.text.replaceAll(RegExp(r'[\s。.]'), '');
          expect(reading, expected, reason: 'line $i contrast=$contrast');
        }
      }
    },
    skip: !Platform.isAndroid,
  );
}
