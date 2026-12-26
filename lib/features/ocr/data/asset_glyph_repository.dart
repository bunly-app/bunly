import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../domain/glyph_model.dart';

class AssetGlyphRepository implements GlyphRepository {
  const AssetGlyphRepository();

  @override
  Future<List<String>> candidates(GlyphPixels pixels) async {
    final model = await rootBundle.load('assets/ocr/bunly-glyph.bin');
    return compute(_recognize, (model, pixels));
  }
}

List<String> _recognize((ByteData, GlyphPixels) input) {
  final normalized = prepareGlyph(input.$2);
  if (normalized == null) return const [];
  return GlyphModel(
    input.$1,
  ).predict(normalized).map((v) => v.character).toList();
}
