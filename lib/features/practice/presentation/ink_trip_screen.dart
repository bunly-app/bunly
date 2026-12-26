import 'dart:math' show Point;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/ink_trip.dart';
import 'fuji_painter.dart';
import 'frog_coach.dart';
import 'dialogue_screen.dart';
import '../../grammar/presentation/listen_button.dart';

class InkTripScreen extends ConsumerStatefulWidget {
  const InkTripScreen({super.key});
  @override
  ConsumerState<InkTripScreen> createState() => _InkTripState();
}

class _InkTripState extends ConsumerState<InkTripScreen>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1850),
  );
  TripStop stop = TripStop.direction;
  final ink = <InkStroke>[];
  bool trace = false, solved = false, assisted = false;
  int independent = 0;
  String? warning;
  bool unreadable = false;
  int? pointer;
  final scroll = ScrollController();

  @override
  void dispose() {
    motion.dispose();
    scroll.dispose();
    super.dispose();
  }

  void play() {
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.value = 1;
    } else {
      motion.forward(from: 0);
    }
  }

  void check(TripStop? picked) {
    if (solved || pointer != null) return;
    if (picked != stop) {
      setState(() {
        assisted = true;
        unreadable = picked == null;
        warning = picked == null
            ? 'Chưa nhận ra nét. Thử viết lớn hơn hoặc bật mẫu.'
            : stop.correction(picked);
        ink.clear();
      });
      return;
    }
    setState(() {
      if (!assisted) independent++;
      warning = null;
      solved = true;
    });
    if (!MediaQuery.disableAnimationsOf(context)) HapticFeedback.lightImpact();
    play();
    if (scroll.hasClients && scroll.offset > 0) scroll.jumpTo(0);
  }

  void next() {
    motion.reset();
    setState(() {
      if (stop == TripStop.photo) independent = 0;
      stop = TripStop.values[(stop.index + 1) % TripStop.values.length];
      solved = assisted = trace = false;
      pointer = null;
      ink.clear();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void draw(int id, Offset p, double side, {bool first = false}) {
    if (solved || (pointer != null && pointer != id)) return;
    final point = Point<double>(
      (100 * p.dx / side).clamp(0, 100),
      (100 * p.dy / side).clamp(0, 100),
    );
    if (first) {
      if (ink.length >= 3) return;
      pointer = id;
      setState(() {
        ink.add([point]);
        warning = null;
      });
    } else if (pointer == id &&
        ink.last.length < 512 &&
        ink.last.last.distanceTo(point) > .5) {
      setState(() => ink.last.add(point));
    }
  }

  Widget pad(ColorScheme c, double side) => Semantics(
    label: 'Ô viết trợ từ. Có thể chọn đáp án bên cạnh.',
    child: SizedBox.square(
      dimension: side,
      child: Listener(
        key: const ValueKey('trip-ink'),
        onPointerDown: (e) =>
            draw(e.pointer, e.localPosition, side, first: true),
        onPointerMove: (e) => draw(e.pointer, e.localPosition, side),
        onPointerUp: (e) {
          if (pointer == e.pointer) {
            draw(e.pointer, e.localPosition, side);
            setState(() => pointer = null);
          }
        },
        onPointerCancel: (e) {
          if (pointer == e.pointer) {
            setState(() {
              pointer = null;
              ink.removeLast();
            });
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) {},
          onVerticalDragUpdate: (_) {},
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _InkPainter(c, trace ? stop.guide : const [], ink),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    final done = solved && stop == TripStop.photo;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vẽ trợ từ'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Text(
              '${stop.index + 1} / 3',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Semantics(
                    image: true,
                    label: 'Núi Phú Sĩ và đoàn tàu bên hồ',
                    child: RepaintBoundary(
                      child: AspectRatio(
                        aspectRatio: 360 / 178,
                        child: CustomPaint(
                          painter: FujiPainter(
                            stop,
                            motion,
                            night: theme.brightness == Brightness.dark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  stop.translation,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: stop.before),
                        TextSpan(
                          text: solved ? stop.kana : ' ＿ ',
                          style: TextStyle(
                            color: c.onPrimaryContainer,
                            backgroundColor: c.primaryContainer,
                          ),
                        ),
                        TextSpan(text: stop.after),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    locale: const Locale('ja'),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      height: 1.45,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (!solved) ...[
                  if (warning == null)
                    const FrogCoach('Viết vào ô hoặc chọn trợ từ')
                  else
                    FrogCoach(
                      unreadable
                          ? 'Mình thử lại nét này nhé!'
                          : 'Cùng xem lại trợ từ nhé!',
                      detail: warning,
                      tone: unreadable ? CoachTone.hint : CoachTone.retry,
                    ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (_, constraints) {
                      final side = (constraints.maxWidth - 91).clamp(
                        142.0,
                        211.0,
                      );
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          pad(c, side),
                          const SizedBox(width: 14),
                          SizedBox(
                            width: 72,
                            child: Column(
                              children: [
                                for (final item in [
                                  TripStop.photo,
                                  TripStop.direction,
                                  TripStop.transport,
                                ])
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    child: SizedBox(
                                      width: 72,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                            horizontal: 4,
                                          ),
                                        ),
                                        onPressed: () => check(item),
                                        child: Text(
                                          item.kana,
                                          locale: const Locale('ja'),
                                          style: const TextStyle(
                                            fontSize: 23,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () => setState(() {
                          trace = !trace;
                          assisted = true;
                          warning = null;
                        }),
                        icon: Icon(
                          trace
                              ? Icons.visibility_off_outlined
                              : Icons.gesture_rounded,
                          size: 20,
                        ),
                        label: Text(trace ? 'Ẩn mẫu' : 'Hiện nét mẫu'),
                      ),
                      IconButton(
                        tooltip: 'Hoàn tác',
                        onPressed: ink.isEmpty || pointer != null
                            ? null
                            : () => setState(ink.removeLast),
                        icon: const Icon(Icons.undo_rounded),
                      ),
                      IconButton(
                        tooltip: 'Xóa nét',
                        onPressed: ink.isEmpty || pointer != null
                            ? null
                            : () => setState(ink.clear),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: ink.isEmpty || pointer != null
                        ? null
                        : () => check(ref.read(readTripInkProvider)(ink)),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Kiểm tra nét viết'),
                  ),
                ] else ...[
                  FrogCoach(
                    done
                        ? 'Qua cả ba chặng rồi! Đập tay nào!'
                        : assisted
                        ? 'Đúng rồi! Mình cùng đi tiếp nhé!'
                        : 'Đúng ngay lần đầu! Giỏi lắm!',
                    tone: CoachTone.finish,
                    key: ValueKey(stop),
                  ),
                  const SizedBox(height: 8),
                  ListenButton(stop.sentence, expanded: true),
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      stop.explanation,
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (done) ...[
                    Text(
                      'Đã đến Phú Sĩ!',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đúng ngay lần đầu, không xem mẫu · $independent/3',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    for (final item in TripStop.values)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          item.sentence,
                          textAlign: TextAlign.center,
                          locale: const Locale('ja'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton.icon(
                    onPressed: done ? () => Navigator.pop(context) : next,
                    icon: Icon(
                      done ? Icons.check_rounded : Icons.arrow_forward_rounded,
                    ),
                    label: Text(done ? 'Xong' : 'Chặng tiếp theo'),
                  ),
                  if (done) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const DialogueScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.forum_outlined),
                      label: const Text('Đối đáp trên đường đi'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: next,
                      child: const Text('Đi lại từ đầu'),
                    ),
                  ] else if (!MediaQuery.disableAnimationsOf(context)) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: play,
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('Xem lại chuyển động'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.colors, this.guide, this.ink);
  final ColorScheme colors;
  final List<InkStroke> guide, ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 100, 100),
      const Radius.circular(9),
    );
    canvas.drawRRect(box, Paint()..color = colors.surfaceContainerLow);
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = colors.outline,
    );
    canvas.clipRRect(box);
    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = .45;
    for (var i = 1.0; i < 100; i += 5) {
      canvas.drawLine(Offset(50, i), Offset(50, i + 2.3), grid);
      canvas.drawLine(Offset(i, 50), Offset(i + 2.3, 50), grid);
    }
    for (final layer in [guide, ink]) {
      final hint = identical(layer, guide);
      final pen = Paint()
        ..color = hint ? colors.primary.withValues(alpha: .21) : colors.primary
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..strokeWidth = hint ? 5.6 : 3.8;
      for (final stroke in layer) {
        final start = Offset(stroke.first.x, stroke.first.y);
        if (stroke.length == 1) {
          canvas.drawCircle(start, 1.8, Paint()..color = pen.color);
        }
        final path = Path()..moveTo(start.dx, start.dy);
        for (final p in stroke.skip(1)) {
          path.lineTo(p.x, p.y);
        }
        canvas.drawPath(path, pen);
        if (hint) {
          canvas.drawCircle(start, 2.3, Paint()..color = colors.primary);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) => true;
}
