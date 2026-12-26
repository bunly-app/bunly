import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, DeviceGestureSettings;
import 'package:flutter/material.dart';
import '../domain/sign_reading.dart';
import '../domain/ocr_draft.dart';
import '../domain/glyph_model.dart';

const invertFilter = ColorFilter.matrix([
  -1,
  0,
  0,
  0,
  255,
  0,
  -1,
  0,
  0,
  255,
  0,
  0,
  -1,
  0,
  255,
  0,
  0,
  0,
  1,
  0,
]);

ColorFilter? _filter(bool contrast, bool negative) => negative
    ? invertFilter
    : contrast
    ? contrastFilter
    : null;

const contrastFilter = ColorFilter.matrix([
  .45,
  .90,
  .15,
  0,
  -56,
  .45,
  .90,
  .15,
  0,
  -56,
  .45,
  .90,
  .15,
  0,
  -56,
  0,
  0,
  0,
  1,
  0,
]);

/// A sign with two separate lines. Only pixels reach the OCR engine.
Future<Uint8List> sampleSign() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xffefe9d9), BlendMode.src);
  canvas.translate(40, 48);
  canvas.rotate(-.025);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 1000, 340),
      const Radius.circular(22),
    ),
    Paint()..color = Colors.white,
  );
  canvas.drawRect(
    const Rect.fromLTWH(48, 168, 952, 2),
    Paint()..color = const Color(0xffcacbbf),
  );
  for (final (i, line) in ['写真を撮ってもいいです。', 'フラッシュは使えません。'].indexed) {
    final label = TextPainter(
      text: TextSpan(
        text: line,
        style: TextStyle(
          fontSize: 68,
          color: i == 0 ? const Color(0xff14543a) : const Color(0xff9a3322),
        ),
      ),
      locale: const Locale('ja'),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(52, 35 + i * 166));
    label.dispose();
  }
  final picture = recorder.endRecording();
  final img = await picture.toImage(1080, 424);
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw const FormatException();
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    img.dispose();
    picture.dispose();
  }
}

/// Crop and upscale only the chosen region. No photo or path leaves the device.
Future<Uint8List> renderRegion(
  ui.Image image,
  Rect unit, {
  required bool contrast,
  bool negative = false,
  double degrees = 0,
}) async {
  final box = unit.intersect(const Rect.fromLTWH(0, 0, 1, 1));
  if (box.isEmpty) throw const FormatException();
  final src = Rect.fromLTWH(
    box.left * image.width,
    box.top * image.height,
    box.width * image.width,
    box.height * image.height,
  );
  final scale = math.min(3.0, 1750 / src.longestSide);
  final width = math.max(1, (src.width * scale).round()),
      height = math.max(1, (src.height * scale).round());
  final angle = degrees * math.pi / 180;
  final w = (width * math.cos(angle).abs() + height * math.sin(angle).abs())
      .ceil();
  final h = (height * math.cos(angle).abs() + width * math.sin(angle).abs())
      .ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(Colors.white, BlendMode.src)
    ..translate(w / 2 + 20, h / 2 + 20)
    ..rotate(angle);
  final pen = Paint()
    ..filterQuality = FilterQuality.high
    ..colorFilter = _filter(contrast, negative);
  canvas.drawImageRect(
    image,
    src,
    Rect.fromCenter(
      center: Offset.zero,
      width: width.toDouble(),
      height: height.toDouble(),
    ),
    pen,
  );
  final picture = recorder.endRecording();
  final output = await picture.toImage(w + 40, h + 40);
  try {
    final data = await output.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw const FormatException();
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    output.dispose();
    picture.dispose();
  }
}

typedef LineTarget = ({Rect box, double degrees});

List<LineTarget> japaneseTargets(List<OcrLine> lines, Size size) {
  if (size.isEmpty) return [];
  final targets = <LineTarget>[];
  for (final line in lines) {
    final area = line.area;
    if (area == null || !RegExp(r'[ぁ-んァ-ン一-鿿]').hasMatch(line.text)) continue;
    final bounds = Rect.fromLTRB(area.left, area.top, area.right, area.bottom);
    if (bounds.isEmpty || !bounds.isFinite) continue;
    final pad = math.min(bounds.height, bounds.width) * .13;
    final crop = bounds.inflate(pad).intersect(Offset.zero & size);
    if (crop.width < 12 || crop.height < 12) continue;
    final angle = area.angle ?? 0;
    targets.add((
      box: Rect.fromLTRB(
        crop.left / size.width,
        crop.top / size.height,
        crop.right / size.width,
        crop.bottom / size.height,
      ),
      degrees: angle.isFinite && angle.abs() <= 20 ? -angle : 0.0,
    ));
  }
  return targets;
}

class RegionScreen extends StatefulWidget {
  const RegionScreen(
    this.bytes, {
    super.key,
    this.sign,
    this.scan,
    this.readGlyph,
    this.onGlyph,
    this.glyphOnly = false,
  });
  final bool glyphOnly;
  final ReadPrintedGlyph? readGlyph;
  final ValueChanged<String>? onGlyph;
  final ScanJapaneseText? scan;
  final SignReading? sign;
  final Uint8List bytes;
  @override
  State<RegionScreen> createState() => _RegionScreenState();
}

class _RegionScreenState extends State<RegionScreen> {
  ui.Image? source;
  Rect region = const Rect.fromLTWH(0, 0, 1, 1);
  Offset? anchor;
  bool contrast = false, busy = false, negative = false, adjusting = false;
  double degrees = 0;
  List<LineTarget> targets = [];
  bool locating = false;
  Future<void> detect() async {
    final img = source;
    if (img == null || busy || widget.scan == null) return;
    setState(() {
      busy = locating = true;
      error = null;
    });
    try {
      // Encode the very same upright pixels as the preview, including EXIF rotation.
      final pixels = await img.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted || pixels == null) return;
      final draft = await widget.scan!.fromBytes(
        pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
      );
      if (!mounted) return;
      final found = japaneseTargets(
        draft?.lines ?? [],
        Size(img.width.toDouble(), img.height.toDouble()),
      );
      if (found.isEmpty) throw const FormatException();
      setState(() {
        targets = found;
        region = const Rect.fromLTWH(0, 0, 1, 1);
        degrees = 0;
        contrast = negative = false;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Chưa tìm thấy dòng tiếng Nhật. Hãy kéo để khoanh tay.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = locating = false);
    }
  }

  void selectAt(Offset position) {
    if (busy || targets.isEmpty) return;
    final hits =
        targets.where((target) => target.box.contains(position)).toList()..sort(
          (a, b) => (a.box.width * a.box.height).compareTo(
            b.box.width * b.box.height,
          ),
        );
    if (hits.isEmpty) return;
    setState(() {
      region = hits.first.box;
      degrees = hits.first.degrees;
      error = null;
    });
  }

  void guide() {
    final sign = widget.sign!;
    final (l, t, r, b) = sign.box;
    region = Rect.fromLTRB(l, t, r, b);
    negative = sign.negative;
    degrees = sign.degrees;
    contrast = sign.contrast;
    targets = [];
    error = null;
  }

  String? error;

  @override
  void initState() {
    super.initState();
    if (widget.sign != null) guide();
    load();
  }

  Future<void> load() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        setState(() => source = frame.image);
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Không đọc được ảnh. Hãy chọn ảnh khác.');
      }
    }
  }

  @override
  void dispose() {
    source?.dispose();
    super.dispose();
  }

  Future<void> readCharacter() async {
    final img = source;
    if (img == null ||
        busy ||
        widget.readGlyph == null ||
        widget.onGlyph == null) {
      return;
    }
    final aspect = region.width * img.width / (region.height * img.height);
    if (aspect < .38 || aspect > 2.2) {
      setState(() => error = 'Khoanh sát một chữ in để xem ba gợi ý.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final w = (region.width * img.width).round().clamp(1, 4096);
      final h = (region.height * img.height).round().clamp(1, 4096);
      if (w < 8 || h < 8) throw const FormatException();
      final angle = degrees * math.pi / 180;
      final scale = 160 / math.max(w, h);
      final width = (scale * w).round(), height = (scale * h).round();
      final rw =
          (width * math.cos(angle).abs() + height * math.sin(angle).abs())
              .ceil();
      final rh =
          (height * math.cos(angle).abs() + width * math.sin(angle).abs())
              .ceil();
      final recorder = ui.PictureRecorder();
      // Keep rotation padding transparent. White padding turns dark paper
      // into a solid foreground block during contrast normalization.
      final c = Canvas(recorder)
        ..translate(rw / 2, rh / 2)
        ..rotate(angle);
      c.drawImageRect(
        img,
        Rect.fromLTWH(
          region.left * img.width,
          region.top * img.height,
          region.width * img.width,
          region.height * img.height,
        ),
        Rect.fromCenter(
          center: Offset.zero,
          width: width.toDouble(),
          height: height.toDouble(),
        ),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = _filter(contrast, negative),
      );
      final picture = recorder.endRecording();
      final tile = await picture.toImage(rw, rh);
      picture.dispose();
      try {
        final pixels = await tile.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (!mounted || pixels == null) return;
        final options = await widget.readGlyph!((
          rgba: pixels.buffer.asUint8List(
            pixels.offsetInBytes,
            pixels.lengthInBytes,
          ),
          width: rw,
          height: rh,
        ));
        if (!mounted) return;
        if (options.isEmpty) throw const FormatException();
        final preview = await tile.toByteData(format: ui.ImageByteFormat.png);
        if (!mounted || preview == null) return;
        final chosen = await showModalBottomSheet<String>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Chọn chữ khớp với ảnh',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Image.memory(
                    preview.buffer.asUint8List(
                      preview.offsetInBytes,
                      preview.lengthInBytes,
                    ),
                    width: 88,
                    height: 88,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final ch in options)
                        FilledButton.tonal(
                          onPressed: () => Navigator.pop(ctx, ch),
                          child: Text(
                            ch,
                            style: Theme.of(ctx).textTheme.headlineMedium,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Bunly nhận 462 chữ in. Nếu chưa đúng, hãy khoanh lại.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Khoanh lại'),
                  ),
                ],
              ),
            ),
          ),
        );
        if (!mounted || chosen == null) return;
        widget.onGlyph!(chosen);
        Navigator.pop(context);
      } finally {
        tile.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Chưa đọc được chữ. Hãy khoanh sát hơn hoặc chỉnh tương phản.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> accept() async {
    if (busy || source == null) return;
    setState(() => busy = true);
    try {
      final png = await renderRegion(
        source!,
        region,
        contrast: contrast,
        negative: negative,
        degrees: degrees,
      );
      if (mounted) Navigator.pop(context, png);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Không xử lý được vùng này. Hãy khoanh lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = source;
    final filter = _filter(contrast, negative);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Khoanh vùng chữ')),
      bottomNavigationBar: img == null
          ? null
          : SafeArea(
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton(
                      onPressed: busy
                          ? null
                          : widget.glyphOnly
                          ? readCharacter
                          : accept,
                      child: Text(
                        busy
                            ? 'Đang xử lý…'
                            : widget.glyphOnly
                            ? 'Nhận một chữ in'
                            : 'Đọc vùng đã chọn',
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.glyphOnly
                    ? 'Kéo khung sát một chữ in. Chọn kết quả để thay phần đã bôi đen hoặc chèn ở con trỏ.'
                    : targets.isNotEmpty
                    ? 'Chạm khung xanh để chọn một dòng hoặc kéo để khoanh nhiều dòng.'
                    : widget.sign == null
                    ? 'Kéo từ góc này sang góc đối diện để chọn một câu hoặc một cột chữ.'
                    : widget.sign!.goal,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (widget.sign != null) ...[
                const SizedBox(height: 4),
                Text(
                  widget.sign!.credit,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: img == null
                    ? Center(
                        child: error == null
                            ? const CircularProgressIndicator()
                            : Text(error!, textAlign: TextAlign.center),
                      )
                    : Center(
                        child: AspectRatio(
                          aspectRatio: img.width / img.height,
                          child: LayoutBuilder(
                            builder: (_, box) {
                              Offset relative(Offset p) => Offset(
                                (p.dx / box.maxWidth).clamp(0, 1),
                                (p.dy / box.maxHeight).clamp(0, 1),
                              );
                              final crop = Rect.fromLTRB(
                                region.left * box.maxWidth,
                                region.top * box.maxHeight,
                                region.right * box.maxWidth,
                                region.bottom * box.maxHeight,
                              );
                              // Small printed characters can be narrower than
                              // Android's pan threshold. Claim short diagonal
                              // drags inside the image before the page scrolls.
                              return MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  gestureSettings: const DeviceGestureSettings(
                                    touchSlop: 2,
                                  ),
                                ),
                                child: GestureDetector(
                                  dragStartBehavior: DragStartBehavior.down,
                                  onTapUp: (e) =>
                                      selectAt(relative(e.localPosition)),
                                  onPanStart: (e) =>
                                      anchor = relative(e.localPosition),
                                  onPanUpdate: (e) {
                                    if (busy || anchor == null) return;
                                    final next = Rect.fromPoints(
                                      anchor!,
                                      relative(e.localPosition),
                                    );
                                    if (next.width * img.width >= 12 &&
                                        next.height * img.height >= 12) {
                                      setState(() {
                                        if (targets.isNotEmpty) {
                                          degrees = 0;
                                        }
                                        region = next;
                                        targets = [];
                                        error = null;
                                      });
                                    }
                                  },
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (filter != null)
                                        ColorFiltered(
                                          colorFilter: filter,
                                          child: RawImage(
                                            image: img,
                                            fit: BoxFit.fill,
                                          ),
                                        )
                                      else
                                        RawImage(image: img, fit: BoxFit.fill),
                                      CustomPaint(
                                        painter: _Mask(crop, targets),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ),
              if (img != null) ...[
                const SizedBox(height: 10),
                if ((!widget.glyphOnly && widget.scan != null) ||
                    (!widget.glyphOnly &&
                        widget.readGlyph != null &&
                        widget.onGlyph != null))
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!widget.glyphOnly && widget.scan != null)
                        TextButton.icon(
                          onPressed: busy ? null : detect,
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: Text(
                            locating ? 'Đang tìm dòng…' : 'Tìm dòng tiếng Nhật',
                          ),
                        ),
                      if (!widget.glyphOnly &&
                          widget.readGlyph != null &&
                          widget.onGlyph != null)
                        TextButton.icon(
                          key: const ValueKey('glyph-read'),
                          onPressed: busy ? null : readCharacter,
                          icon: const Icon(Icons.translate),
                          label: const Text('Nhận một chữ in'),
                        ),
                    ],
                  ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      error!,
                      style: TextStyle(color: colors.onErrorContainer),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              region = const Rect.fromLTWH(0, 0, 1, 1);
                              targets = [];
                              error = null;
                              degrees = 0;
                              negative = contrast = false;
                            }),
                      child: const Text('Cả ảnh'),
                    ),
                    if (widget.sign != null)
                      TextButton(
                        onPressed: busy ? null : () => setState(guide),
                        child: const Text('Vùng gợi ý'),
                      ),
                    IconButton(
                      tooltip: 'Xoay 90°',
                      onPressed: busy
                          ? null
                          : () =>
                                setState(() => degrees = (degrees + 90) % 360),
                      icon: const Icon(Icons.rotate_right),
                    ),
                    IconButton(
                      tooltip: 'Cân chữ',
                      onPressed: busy
                          ? null
                          : () => setState(() => adjusting = !adjusting),
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
                if (adjusting) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      SizedBox(
                        width: 46,
                        child: Text(
                          '${degrees.round()}°',
                          textAlign: TextAlign.end,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          min: -180,
                          max: 180,
                          divisions: 360,
                          value: degrees > 180 ? degrees - 360 : degrees,
                          onChanged: busy
                              ? null
                              : (v) => setState(() => degrees = v),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đặt thẳng',
                        onPressed: busy
                            ? null
                            : () => setState(() => degrees = 0),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      label: const Text('Tăng tương phản'),
                      selected: contrast,
                      onSelected: busy
                          ? null
                          : (v) => setState(() {
                              contrast = v;
                              negative = false;
                            }),
                    ),
                    FilterChip(
                      label: const Text('Đảo màu'),
                      selected: negative,
                      onSelected: busy
                          ? null
                          : (v) => setState(() {
                              negative = v;
                              contrast = false;
                            }),
                    ),
                  ],
                ),
                if (degrees != 0 || adjusting) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 72,
                      child: CustomPaint(
                        size: const Size(double.infinity, 72),
                        painter: _Preview(img, region, degrees, filter),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Mask extends CustomPainter {
  const _Mask(this.rect, this.targets);
  final Rect rect;
  final List<LineTarget> targets;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(rect),
      Paint()..color = Colors.black54,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = const Color(0xff00b883)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    for (final target in targets) {
      final box = target.box;
      final frame = Rect.fromLTRB(
        box.left * size.width,
        box.top * size.height,
        box.right * size.width,
        box.bottom * size.height,
      );
      if (frame == rect) continue;
      canvas.drawRect(frame, Paint()..color = const Color(0x2600d4b5));
      canvas.drawRect(
        frame,
        Paint()
          ..color = const Color(0xff00c9a7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
    for (final p in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawCircle(p, 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Mask old) => rect != old.rect || targets != old.targets;
}

class _Preview extends CustomPainter {
  const _Preview(this.source, this.region, this.degrees, this.filter);
  final ui.Image source;
  final Rect region;
  final double degrees;
  final ColorFilter? filter;
  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
      region.left * source.width,
      region.top * source.height,
      region.width * source.width,
      region.height * source.height,
    );
    final angle = degrees * math.pi / 180;
    final w =
        src.width * math.cos(angle).abs() + src.height * math.sin(angle).abs();
    final h =
        src.height * math.cos(angle).abs() + src.width * math.sin(angle).abs();
    final scale = math.min(size.width / w, size.height / h);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angle);
    canvas.drawImageRect(
      source,
      src,
      Rect.fromCenter(
        center: Offset.zero,
        width: src.width * scale,
        height: src.height * scale,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = filter,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Preview old) =>
      old.region != region ||
      old.degrees != degrees ||
      old.filter != filter ||
      old.source != source;
}
