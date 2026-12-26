// Debug entry point for the four public fixtures bundled with the app.
// Do not use for gallery images. No image or transcript leaves the test machine.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bunly/features/ocr/data/mlkit_ocr_repository.dart';
import 'package:bunly/features/ocr/domain/ocr_draft.dart';
import 'package:bunly/features/ocr/presentation/region_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:bunly/features/ocr/domain/sign_reading.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode || !Platform.isAndroid) return;
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: Text('Bunly • OCR')),
    ),
  );
  final repo = MlKitOcrRepository();
  final scan = ScanJapaneseText(repo);
  try {
    for (final (i, fixture) in streetSigns.indexed) {
      final data = await rootBundle.load(fixture.asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final (l, t, r, b) = fixture.box;
      final codec = await ui.instantiateImageCodec(bytes);
      final img = (await codec.getNextFrame()).image;
      codec.dispose();
      try {
        for (final mode in ['full', 'crop', 'contrast', 'guided']) {
          final watch = Stopwatch()..start();
          var text = '';
          try {
            final draft = mode == 'full'
                ? await scan.fromBytes(bytes)
                : await scan.fromBytes(
                    await renderRegion(
                      img,
                      Rect.fromLTRB(l, t, r, b),
                      negative: mode == 'guided' && fixture.negative,
                      degrees: mode == 'guided' ? fixture.degrees : 0,
                      contrast:
                          mode == 'contrast' ||
                          (mode == 'guided' && fixture.contrast),
                    ),
                  );
            text = draft?.text ?? '';
          } on OcrException catch (e) {
            if (e.kind != OcrFailureKind.emptyText) rethrow;
          }
          debugPrintSynchronously(
            'BUNLY_OCR ${jsonEncode({'id': i, 'mode': mode, 'ms': watch.elapsedMilliseconds, 'target': fixture.reference, 'read': text})}',
          );
        }
      } finally {
        img.dispose();
      }
    }
    debugPrintSynchronously('BUNLY_OCR_FINISHED');
  } catch (e) {
    debugPrintSynchronously('BUNLY_OCR_FAILURE $e');
  } finally {
    await repo.dispose();
  }
}
