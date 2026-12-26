// Exercise the deployed preprocessing and weights on the frozen NDL-3 tiles.
// Emits aggregate counts only. The 4-pixel white margin mimics a tight crop.
import 'dart:typed_data';
import 'dart:io';
import 'package:bunly/features/ocr/domain/glyph_model.dart';

void main(List<String> args) {
  const path = 'build/tutor/glyph';
  final name = switch (args) {
    [] => 'test',
    ['--audit'] => 'audit',
    _ => throw ArgumentError('Expected no flags or --audit'),
  };
  final labels = File('$path/$name.txt').readAsStringSync();
  final data = File('$path/$name.raw').readAsBytesSync();
  final model = GlyphModel(
    ByteData.sublistView(File('assets/ocr/bunly-glyph.bin').readAsBytesSync()),
  );
  if ((name == 'test' && labels.length != 9225) ||
      labels.isEmpty ||
      labels.length * 1024 != data.length) {
    throw StateError('Expected the frozen test set');
  }
  final rgba = Uint8List(40 * 40 * 4)..fillRange(0, 40 * 40 * 4, 255);
  int top1 = 0, top3 = 0, empty = 0;
  final totals = [0, 0], hits = [0, 0];
  final clock = Stopwatch()..start();
  for (var i = 0; i < labels.length; i++) {
    var ink = 0;
    for (var y = 0; y < 32; y++) {
      for (var x = 0; x < 32; x++) {
        final v = 255 - data[i * 1024 + y * 32 + x];
        ink += 255 - v;
        final offset = ((y + 4) * 40 + x + 4) * 4;
        rgba[offset] = rgba[offset + 1] = rgba[offset + 2] = v;
      }
    }
    final bucket = ink < 55 * 1024 ? 0 : 1;
    totals[bucket]++;
    final features = prepareGlyph((rgba: rgba, width: 40, height: 40));
    if (features == null) {
      empty++;
      continue;
    }
    final guesses = model.predict(features);
    if (guesses.first.character == labels[i]) {
      top1++;
      hits[bucket]++;
    }
    if (guesses.any((g) => g.character == labels[i])) top3++;
  }
  stdout.writeln(
    'n=${labels.length} top1=$top1 top3=$top3 empty=$empty desktopMs=${clock.elapsedMilliseconds}',
  );
  stdout.writeln('Mean ink <55 vs >=55, top1 hits=$hits totals=$totals');
}
