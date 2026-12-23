import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../domain/ocr_draft.dart';
import '../domain/sign_reading.dart';
import 'region_screen.dart';

typedef _Reading = ({String text, int ms, int edits, bool failed});
typedef _Pair = ({SignReading sign, _Reading full, _Reading guided});

class SignCheckScreen extends ConsumerStatefulWidget {
  const SignCheckScreen({super.key});
  @override
  ConsumerState<SignCheckScreen> createState() => _CheckState();
}

class _CheckState extends ConsumerState<SignCheckScreen> {
  final rows = <_Pair>[];
  bool running = true;
  bool interrupted = false;
  String? problem;

  @override
  void initState() {
    super.initState();
    run();
  }

  Future<_Reading> read(
    SignReading sign,
    Uint8List bytes, {
    required bool guided,
  }) async {
    final watch = Stopwatch()..start();
    String text = '';
    var failed = false;
    try {
      final draft = await ref.read(scanJapaneseTextProvider).fromBytes(bytes);
      if (draft == null) failed = true;
      text = draft?.text ?? '';
    } on OcrException catch (e) {
      failed = e.kind != OcrFailureKind.emptyText;
    }
    watch.stop();
    return (
      text: text,
      ms: watch.elapsedMilliseconds,
      failed: failed,
      edits: signDistance(sign.reference, text, withinPage: !guided),
    );
  }

  Future<void> run() async {
    try {
      for (final sign in streetSigns) {
        if (!mounted || interrupted) return;
        final data = await rootBundle.load(sign.asset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (!mounted || interrupted) return;
        final full = await read(sign, bytes, guided: false);
        if (!mounted || interrupted) return;
        final codec = await ui.instantiateImageCodec(bytes);
        late final Uint8List crop;
        try {
          final img = (await codec.getNextFrame()).image;
          try {
            final (l, t, r, b) = sign.box;
            crop = await renderRegion(
              img,
              Rect.fromLTRB(l, t, r, b),
              contrast: sign.contrast,
              negative: sign.negative,
              degrees: sign.degrees,
            );
          } finally {
            img.dispose();
          }
        } finally {
          codec.dispose();
        }
        if (!mounted || interrupted) return;
        final guided = await read(sign, crop, guided: true);
        if (!mounted || interrupted) return;
        setState(() => rows.add((sign: sign, full: full, guided: guided)));
      }
    } catch (_) {
      problem = 'Không thể đọc hết bộ ảnh. Thử lại sau.';
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = streetSigns.length;
    final valid = rows.where((r) => !r.full.failed && !r.guided.failed);
    final exactFull = valid.where((r) => r.full.edits == 0).length;
    final exactGuide = valid.where((r) => r.guided.edits == 0).length;
    final theme = Theme.of(context);
    String label(_Reading item) => item.failed
        ? 'Lỗi'
        : item.edits == 0
        ? 'Khớp'
        : '${item.edits} sửa';
    return Scaffold(
      appBar: AppBar(title: const Text('Đo OCR trên ảnh thật')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (running) ...[
              Text(
                'Đang đọc ảnh ${(rows.length + 1).clamp(1, count)} / $count',
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(value: rows.length / count),
              const SizedBox(height: 8),
              TextButton(
                onPressed: interrupted
                    ? null
                    : () => setState(() => interrupted = true),
                child: const Text('Dừng đo'),
              ),
            ] else ...[
              Text(
                interrupted ? 'Đã dừng đo' : 'Kết quả đối chiếu',
                style: theme.textTheme.titleLarge,
              ),
              if (problem != null) ...[
                const SizedBox(height: 6),
                Text(
                  problem!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (rows.length != valid.length) ...[
                const SizedBox(height: 6),
                Text(
                  '${rows.length - valid.length} ảnh gặp lỗi kỹ thuật.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ],
            if (valid.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Cả ảnh · $exactFull/${valid.length} khớp',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Vùng gợi ý · $exactGuide/${valid.length} khớp',
                style: theme.textTheme.titleMedium,
              ),
            ],
            const SizedBox(height: 10),
            const Text(
              'Chạm từng ảnh để xem chữ máy đọc được. Trước mũi tên là cả ảnh, sau mũi tên là vùng đã chọn.',
            ),
            const SizedBox(height: 12),
            for (final row in rows)
              ExpansionTile(
                key: PageStorageKey(row.sign.title),
                tilePadding: EdgeInsets.zero,
                title: Text(row.sign.title),
                subtitle: Text('${label(row.full)}  →  ${label(row.guided)}'),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Câu trên biển', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(row.sign.reference, locale: const Locale('ja')),
                  for (final (name, reading) in [
                    ('Cả ảnh', row.full),
                    ('Vùng gợi ý', row.guided),
                  ]) ...[
                    const SizedBox(height: 10),
                    Text(
                      '$name · ${reading.ms} ms',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reading.failed
                          ? 'Không xử lý được ảnh'
                          : reading.text.isEmpty
                          ? 'Không thấy chữ'
                          : reading.text,
                      locale: const Locale('ja'),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            if (!running) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    rows.clear();
                    running = true;
                    interrupted = false;
                    problem = null;
                  });
                  run();
                },
                child: const Text('Đo lại'),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Cả ảnh tìm đoạn gần câu đích nhất. Vùng gợi ý so toàn bộ phần đã khoanh. Đếm số ký tự cần thêm, xóa hoặc thay, bỏ qua khoảng trắng. Thời gian chỉ tính lúc đọc ảnh. Bộ mẫu nhỏ này không đại diện cho mọi ảnh.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
