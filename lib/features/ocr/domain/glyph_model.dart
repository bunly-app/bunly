import 'dart:math' as math;
import 'dart:typed_data';

typedef GlyphGuess = ({String character, double score});
typedef GlyphPixels = ({Uint8List rgba, int width, int height});

abstract interface class GlyphRepository {
  Future<List<String>> candidates(GlyphPixels pixels);
}

class ReadPrintedGlyph {
  const ReadPrintedGlyph(this.repository);
  final GlyphRepository repository;
  Future<List<String>> call(GlyphPixels image) => repository.candidates(image);
}

/// A 24x24 foreground crop, three 3x3 convolutions and a linear head.
/// Input weights use PyTorch's contiguous OIHW layout with batch norm folded in.
class GlyphModel {
  GlyphModel(ByteData bytes) {
    if (bytes.lengthInBytes < 12 ||
        bytes.getUint32(0, Endian.big) != 0x424e4732) {
      throw const FormatException('Invalid glyph pack');
    }
    count = bytes.getUint32(4, Endian.little);
    final expected =
        12 + count * 4 + 4 * (16 * 10 + 32 * 145 + 48 * 289 + count * 1729);
    if (count < 3 ||
        count > 4096 ||
        bytes.getUint32(8, Endian.little) != 1728 ||
        bytes.lengthInBytes != expected) {
      throw const FormatException('Invalid glyph dimensions');
    }
    alphabet = List.generate(
      count,
      (i) => String.fromCharCode(bytes.getUint32(12 + i * 4, Endian.little)),
    );
    final offset = 12 + count * 4;
    if (Endian.host != Endian.little ||
        (bytes.offsetInBytes + offset) % 4 != 0) {
      weights = Float32List.fromList(
        List.generate(
          (expected - offset) ~/ 4,
          (i) => bytes.getFloat32(offset + 4 * i, Endian.little),
        ),
      );
    } else {
      weights = Float32List.view(
        bytes.buffer,
        bytes.offsetInBytes + offset,
        (expected - offset) ~/ 4,
      );
    }
  }
  late final int count;
  late final List<String> alphabet;
  late final Float32List weights;

  List<GlyphGuess> predict(Float32List input) {
    if (input.length != 576) throw const FormatException('Invalid crop size');
    var cursor = 0;
    Float32List layer(Float32List x, int n, int channels, int out, bool pool) {
      final size = pool ? n ~/ 2 : n;
      final result = Float32List(out * size * size);
      final bias = cursor + out * channels * 9;
      for (var o = 0; o < out; o++) {
        final base = o * size * size;
        for (var y = 0; y < n; y++) {
          for (var col = 0; col < n; col++) {
            var total = weights[bias + o];
            for (var c = 0; c < channels; c++) {
              final kernel = cursor + 9 * (o * channels + c);
              for (var j = 0; j < 3; j++) {
                final row = y + j - 1;
                if (row < 0 || row >= n) continue;
                final pos = (c * n + row) * n + col;
                final k = kernel + j * 3;
                if (col > 0) total += x[pos - 1] * weights[k];
                total += x[pos] * weights[k + 1];
                if (col < n - 1) total += x[pos + 1] * weights[k + 2];
              }
            }
            final target =
                base + (pool ? (y ~/ 2) * size + col ~/ 2 : y * size + col);
            if (total > result[target]) result[target] = total;
          }
        }
      }
      cursor = bias + out;
      return result;
    }

    final a = layer(input, 24, 1, 16, true);
    final b = layer(a, 12, 16, 32, true);
    final x = layer(b, 6, 32, 48, false);
    final bias = cursor + count * x.length;
    final candidates = <GlyphGuess>[];
    for (var i = 0; i < count; i++) {
      var score = weights[bias + i];
      for (var j = 0; j < x.length; j++) {
        score += x[j] * weights[cursor++];
      }
      candidates.add((character: alphabet[i], score: score));
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.take(3).toList();
  }
}

/// Ignore border color, find the foreground on either light or dark stock.
/// Blank or heavily clipped selections are left for manual adjustment.
Float32List? prepareGlyph(GlyphPixels image) {
  final w = image.width, h = image.height, raw = image.rgba;
  if (w < 8 || h < 8 || raw.length != 4 * w * h) return null;
  final gray = Uint8List(w * h);
  final hist = List.filled(256, 0);
  var border = 0, edges = 0, visible = 0;
  bool opaque(int i) => raw[i * 4 + 3] == 255;
  for (var i = 0; i < gray.length; i++) {
    if (!opaque(i)) continue;
    visible++;
    final v =
        (raw[4 * i] * 77 + raw[4 * i + 1] * 150 + raw[4 * i + 2] * 29) >> 8;
    gray[i] = v;
    hist[v]++;
    if (i < w ||
        i >= gray.length - w ||
        i % w == 0 ||
        i % w == w - 1 ||
        !opaque(i - 1) ||
        !opaque(i + 1) ||
        !opaque(i - w) ||
        !opaque(i + w)) {
      border += v;
      edges++;
    }
  }
  int quantile(double q) {
    var n = 0;
    for (var i = 0; i < 256; i++) {
      n += hist[i];
      if (n >= visible * q) return i;
    }
    return 255;
  }

  if (visible < 64 || edges == 0) return null;
  final lo = quantile(.025), hi = quantile(.975);
  if (hi - lo < 35) return null;
  final dark = border / edges > (hi + lo) / 2;
  double ink(int v) => ((dark ? hi - v : v - lo) / (hi - lo)).clamp(0.0, 1.0);
  var left = w, right = -1, top = h, bottom = -1, total = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!opaque(y * w + x) || ink(gray[y * w + x]) < .45) continue;
      total++;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
  }
  if (total < 10 ||
      total > visible * .70 ||
      right - left < 2 ||
      bottom - top < 2) {
    return null;
  }
  final side = math.max(right - left, bottom - top) + 1;
  final x0 = (right + left + 1 - side) ~/ 2,
      y0 = (bottom + top + 1 - side) ~/ 2;
  // Area-resample rather than assigning a whole source pixel to one bin.
  // Fractional contributions avoid stripes when a crop is not a multiple of 24.
  final result = Float32List(576);
  final cell = side / 24.0;
  for (var y = 0; y < 24; y++) {
    final y1 = y * cell, y2 = (y + 1) * cell;
    for (var x = 0; x < 24; x++) {
      final x1 = x * cell, x2 = (x + 1) * cell;
      var sum = 0.0;
      for (var r = y1.floor(); r < y2.ceil(); r++) {
        final row = y0 + r;
        if (row < top || row > bottom) continue;
        final sy = math.min(y2, r + 1.0) - math.max(y1, r.toDouble());
        for (var c = x1.floor(); c < x2.ceil(); c++) {
          final col = x0 + c;
          if (col < left || col > right || !opaque(row * w + col)) continue;
          final sx = math.min(x2, c + 1.0) - math.max(x1, c.toDouble());
          sum += sx * sy * ink(gray[row * w + col]);
        }
      }
      result[y * 24 + x] = sum;
    }
  }
  final scale = 576 / (side * side);
  final mean = result.reduce((a, b) => a + b) * scale / 576;
  double variance = 0;
  for (var i = 0; i < 576; i++) {
    result[i] = result[i] * scale - mean;
    variance += result[i] * result[i];
  }
  final stdev = math.max(.035, math.sqrt(variance / 576));
  for (var i = 0; i < 576; i++) {
    result[i] /= stdev;
  }
  return result;
}
