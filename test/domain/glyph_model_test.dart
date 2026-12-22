import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:bunly/features/ocr/domain/glyph_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Dart reproduces the top PyTorch logit and character for all eight probes',
    () {
      final model = GlyphModel(
        ByteData.sublistView(
          File('assets/ocr/bunly-glyph.bin').readAsBytesSync(),
        ),
      );
      expect(model.count, 462);
      final rows =
          jsonDecode(File('test/fixtures/glyph_probe.json').readAsStringSync())
              as List;
      expect(rows, hasLength(8));
      for (final row in rows) {
        final x = Float32List.fromList(
          (row['features'] as List).cast<double>(),
        );
        final candidates = model.predict(x);
        expect(candidates, hasLength(3));
        expect(candidates.first.character, row['best']);
        expect(candidates.first.character, row['expected']);
        expect(candidates.first.score, closeTo(row['maxLogit'], .001));
      }
    },
  );
  test('A blank or invalid selection does not invent a character', () {
    expect(
      prepareGlyph((width: 80, height: 60, rgba: Uint8List(80 * 60 * 4))),
      isNull,
    );
    expect(prepareGlyph((width: 2, height: 1, rgba: Uint8List(8))), isNull);
    expect(() => GlyphModel(ByteData(17)), throwsFormatException);
  });
  test(
    'Dark paper and light paper produce identical inputs for the same ink',
    () {
      Float32List input(bool dark, {bool rotatedPadding = false}) {
        final pixels = Uint8List(64 * 64 * 4);
        for (var y = 0; y < 64; y++) {
          for (var x = 0; x < 64; x++) {
            final foreground =
                x >= 12 &&
                x < 52 &&
                y >= 10 &&
                y < 54 &&
                (x < 17 || x >= 47 || y < 14 || y >= 50 || y >= 30 && y < 34);
            final i = (64 * y + x) * 4;
            pixels.fillRange(i, i + 3, foreground == dark ? 255 : 0);
            pixels[i + 3] =
                rotatedPadding && ((x - 31.5).abs() + (y - 31.5).abs() > 45)
                ? 0
                : 255;
          }
        }
        return prepareGlyph((width: 64, height: 64, rgba: pixels))!;
      }

      expect(input(true), orderedEquals(input(false)));
      expect(input(true, rotatedPadding: true), orderedEquals(input(true)));
    },
  );
}
