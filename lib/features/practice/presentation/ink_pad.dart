import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show EagerGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../settings/domain/japanese_packs.dart';

class InkDraft {
  final strokes = <List<Offset>>[];
  void clear() => strokes.clear();
}

class InkPad extends ConsumerStatefulWidget {
  const InkPad({
    super.key,
    required this.draft,
    required this.controller,
    required this.onText,
    required this.onDone,
  });
  final InkDraft draft;
  final TextEditingController controller;
  final VoidCallback onDone;
  final ValueChanged<String> onText;
  @override
  ConsumerState<InkPad> createState() => _InkPadState();
}

class _InkPadState extends ConsumerState<InkPad> {
  static const channel = MethodChannel('app.bunly.bunly/ink');
  bool ready = false, busy = false, downloading = false, recognizing = false;
  bool _hasManager = false;
  String? error;
  List<String> choices = const [];
  int? pointer;
  int revision = 0;
  Timer? idle;
  bool inFlight = false;
  bool queued = false;
  List<List<Offset>> get strokes => widget.draft.strokes;

  @override
  void initState() {
    super.initState();
    _hasManager = ref.read(japanesePackRepositoryProvider) != null;
    if (_hasManager) {
      ready = ref.read(japanesePacksControllerProvider).handwriting.isReady;
      if (!ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(
              ref
                  .read(japanesePacksControllerProvider.notifier)
                  .ensurePack(JapanesePackKind.handwriting),
            );
          }
        });
      }
    } else {
      prepare('ready');
    }
  }

  @override
  void dispose() {
    idle?.cancel();
    revision++;
    super.dispose();
  }

  Future<void> prepare(String operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      downloading = operation == 'download';
      error = null;
    });
    try {
      final ok = await channel
          .invokeMethod<bool>(operation)
          .timeout(Duration(seconds: downloading ? 100 : 45));
      if (!mounted) return;
      ready = ok == true;
      if (!ready && downloading) {
        error = 'Chưa tải được. Kiểm tra kết nối rồi thử lại.';
      }
      if (ready && strokes.isNotEmpty) schedule();
    } on Exception {
      if (mounted) error = 'Chưa nhận dạng được. Bạn có thể gõ tiếp.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void invalidate() {
    idle?.cancel();
    revision++;
    queued = false;
    recognizing = false;
    choices = const [];
    error = null;
  }

  void schedule() {
    idle?.cancel();
    if (strokes.isEmpty || pointer != null) return;
    idle = Timer(const Duration(milliseconds: 430), recognize);
  }

  Future<void> recognize() async {
    idle?.cancel();
    if (!mounted || pointer != null || strokes.isEmpty) return;
    if (inFlight) {
      queued = true;
      return;
    }
    final token = revision;
    inFlight = true;
    setState(() {
      recognizing = true;
      error = null;
    });
    final data = [
      for (final stroke in strokes)
        [
          for (final pt in stroke) [pt.dx, pt.dy],
        ],
    ];
    final field = widget.controller.value;
    final end = field.selection.isValid
        ? field.selection.start
        : field.text.length;
    final prefix = field.text
        .substring(0, end)
        .characters
        .takeLast(20)
        .toString();
    try {
      final values = await channel
          .invokeListMethod<String>('read', {
            'strokes': data,
            'prefix': prefix,
            'width': context.size!.width,
            'height': 156.0,
          })
          .timeout(const Duration(seconds: 12));
      if (!mounted || token != revision) return;
      choices = (values ?? [])
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .take(6)
          .toList();
      if (choices.isEmpty) error = 'Chưa nhận ra chữ. Thử thêm nét.';
    } on Exception {
      if (mounted && token == revision) error = 'Chưa đọc được. Chạm thử lại.';
    } finally {
      inFlight = false;
      if (mounted) {
        setState(() => recognizing = false);
        if (queued) {
          queued = false;
          unawaited(recognize());
        }
      }
    }
  }

  void choose(String text) {
    if (pointer != null || !choices.contains(text)) return;
    setState(() {
      invalidate();
      widget.draft.clear();
    });
    widget.onText(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_hasManager) {
      ref.listen<bool>(
        japanesePacksControllerProvider.select((s) => s.handwriting.isReady),
        (prev, next) {
          if (next && !ready) {
            setState(() => ready = true);
            if (strokes.isNotEmpty) schedule();
          }
        },
      );
      final pack = ref.watch(
        japanesePacksControllerProvider.select((s) => s.handwriting),
      );
      if (!ready && !pack.isReady) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              if (pack.isWorking)
                const LinearProgressIndicator()
              else
                TextButton(
                  onPressed: () => unawaited(
                    ref
                        .read(japanesePacksControllerProvider.notifier)
                        .retryPack(JapanesePackKind.handwriting),
                  ),
                  child: const Text('Tải gói viết tay tiếng Nhật'),
                ),
              const SizedBox(height: 8),
              Text(
                pack.isWorking
                    ? 'Đang tự động cài gói viết tay tiếng Nhật…'
                    : (pack.errorMessage ?? 'Nét viết được xử lý trên máy.'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }
    } else if (!ready) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            if (busy)
              const LinearProgressIndicator()
            else
              TextButton(
                onPressed: () => prepare('download'),
                child: const Text('Tải gói viết tay tiếng Nhật'),
              ),
            const SizedBox(height: 8),
            Text(
              error ??
                  (busy
                      ? (downloading
                            ? 'Đang tải gói tiếng Nhật…'
                            : 'Đang kiểm tra gói viết tay…')
                      : 'Nét viết được xử lý trên máy.'),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(24) + 32,
          child: choices.isNotEmpty
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (index, candidate) in choices.indexed)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            key: ValueKey('ink-candidate-$index'),
                            backgroundColor: index == 0
                                ? colors.primaryContainer
                                : colors.surface,
                            onPressed: () => choose(candidate),
                            label: Text(
                              candidate,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: index == 0
                                        ? colors.onPrimaryContainer
                                        : colors.onSurface,
                                  ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : Center(
                  child: recognizing
                      ? const LinearProgressIndicator()
                      : error != null
                      ? TextButton(onPressed: recognize, child: Text(error!))
                      : Text(
                          strokes.isEmpty
                              ? 'Viết từng cụm, chạm gợi ý để nối câu'
                              : 'Nhấc bút để xem gợi ý',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                ),
        ),
        const SizedBox(height: 8),
        Listener(
          key: const ValueKey('ink-canvas'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (busy || pointer != null) return;
            pointer = e.pointer;
            setState(() {
              invalidate();
              strokes.add([e.localPosition]);
            });
          },
          onPointerMove: (e) {
            if (e.pointer == pointer) {
              setState(() => strokes.last.add(e.localPosition));
            }
          },
          onPointerUp: (e) {
            if (e.pointer == pointer) {
              setState(() => pointer = null);
              schedule();
            }
          },
          onPointerCancel: (e) {
            if (e.pointer == pointer) {
              setState(() => pointer = null);
              schedule();
            }
          },
          child: RawGestureDetector(
            gestures: <Type, GestureRecognizerFactory>{
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: colors.surfaceContainerHighest,
                child: CustomPaint(
                  size: const Size(double.infinity, 156),
                  painter: _Pen(strokes, colors.onSurface),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            IconButton(
              tooltip: 'Hoàn tác nét',
              onPressed: strokes.isEmpty || pointer != null
                  ? null
                  : () {
                      setState(() {
                        invalidate();
                        strokes.removeLast();
                      });
                      schedule();
                    },
              icon: const Icon(Icons.undo),
            ),
            TextButton(
              onPressed: strokes.isEmpty || pointer != null
                  ? null
                  : () => setState(() {
                      invalidate();
                      strokes.clear();
                    }),
              child: const Text('Xóa nét'),
            ),
            TextButton.icon(
              onPressed: pointer != null ? null : widget.onDone,
              icon: const Icon(Icons.check),
              label: const Text('Viết xong'),
            ),
          ],
        ),
      ],
    );
  }
}

class _Pen extends CustomPainter {
  _Pen(this.strokes, this.color);
  final List<List<Offset>> strokes;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    for (final line in strokes) {
      canvas.drawCircle(line.first, 1.5, p);
      for (int i = 1; i < line.length; i++) {
        canvas.drawLine(line[i - 1], line[i], p);
      }
    }
  }

  @override
  bool shouldRepaint(_Pen oldDelegate) => true;
}
