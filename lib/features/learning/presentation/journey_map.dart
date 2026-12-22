import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../domain/journey.dart';
import '../../settings/domain/companion.dart';
import '../../settings/presentation/frog.dart';
import 'journey_bubble.dart';
import 'milestone_burst.dart';

class JourneyMap extends StatefulWidget {
  const JourneyMap({
    super.key,
    required this.chapters,
    required this.selected,
    required this.visible,
    required this.pet,
    required this.onSelect,
    required this.availableHeight,
    required this.onStart,
    required this.onDetails,
  });
  final List<JourneyChapter> chapters;
  final int selected;
  final bool visible;
  final Companion pet;
  final ValueChanged<int> onSelect;
  final double availableHeight;
  final VoidCallback onStart, onDetails;

  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    value: 1,
  );
  late int to = widget.selected;
  late double from = to.toDouble();
  bool afterLesson = false;

  // Keep the fractional position so a new tap can redirect a hop in flight.
  double get location {
    if (motion.isCompleted) return to.toDouble();
    final t = afterLesson
        ? ((motion.value - .2) / .8).clamp(0.0, 1.0)
        : motion.value;
    return from + (to - from) * t;
  }

  late int completed = countDone;
  int get countDone => widget.chapters.where((c) => c.done).length;
  FrogMood mood = FrogMood.smile;
  bool reduced = false;
  int celebration = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) motion.value = 1;
  }

  @override
  void didUpdateWidget(JourneyMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Don't play the trip behind the tutor or the grammar detail route.
    if (!widget.visible) return;
    final done = countDone;
    if (widget.selected != to || done != completed) {
      final earned = done > completed;
      if (earned && !reduced) celebration++;
      mood = earned ? FrogMood.joy : FrogMood.smile;
      completed = done;
      animate(widget.selected, earned: earned);
    }
  }

  void animate(int target, {bool earned = false}) {
    from = location;
    to = target;
    afterLesson = earned && from != to;
    if (reduced) {
      motion.value = 1;
      return;
    }
    final distance = (to - from).abs();
    motion.duration = Duration(
      milliseconds: from == to
          ? 560
          : earned
          ? 320 + (820 * distance).round()
          : math.max(160, (460 * distance).round()),
    );
    motion.forward(from: 0);
  }

  void greet() {
    if (motion.isAnimating) return;
    widget.onSelect(to);
    setState(() {
      mood = FrogMood.values[(mood.index + 1) % FrogMood.values.length];
      animate(to);
    });
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Leave a clear lane for each numbered stop, including at large text sizes.
      final beside =
          box.maxWidth >= 320 &&
          widget.availableHeight >= 668 &&
          MediaQuery.textScalerOf(context).scale(16) <= 17.6;
      final height = beside
          ? widget.availableHeight.clamp(668.0, 780.0)
          : (widget.availableHeight - 200).clamp(392.0, 580.0);
      final size = Size(box.maxWidth, height);
      final trail = _Trail(size, widget.chapters.length, beside: beside);
      final frogSize = beside
          ? (size.width * .25).clamp(80.0, 104.0)
          : (size.height * .19).clamp(74.0, 110.0);
      final finished = completed == widget.chapters.length;
      final stop = trail.stops[to];
      final left = stop.dx < size.width / 2;
      final bubbleWidth =
          (left ? size.width - stop.dx : stop.dx) - frogSize * .54 - 12;
      final bubble = AnimatedBuilder(
        animation: motion,
        builder: (context, _) {
          if (!motion.isCompleted || !widget.visible || widget.selected != to) {
            return const SizedBox.shrink();
          }
          return JourneyBubble(
            key: ValueKey(widget.chapters[to].id),
            chapter: widget.chapters[to],
            number: to + 1,
            petName: widget.pet.name,
            beside: beside,
            frogOnLeft: left,
            onStart: widget.onStart,
            onDetails: widget.onDetails,
          );
        },
      );
      final map = SizedBox.fromSize(
        size: size,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/fuji_map.png',
                fit: BoxFit.fill,
                cacheWidth: 1080,
                excludeFromSemantics: true,
              ),
            ),
            Positioned.fill(child: CustomPaint(painter: _Road(trail))),
            for (final (i, point) in trail.stops.indexed)
              Positioned(
                left: point.dx - 34,
                top: point.dy - 25,
                width: 68,
                height: 52,
                child: _Stone(
                  key: ValueKey('journey-${widget.chapters[i].id}'),
                  number: i + 1,
                  pattern: widget.chapters[i].title,
                  selected: widget.selected == i,
                  stage: widget.chapters[i].status,
                  onTap: i == to ? greet : () => widget.onSelect(i),
                ),
              ),
            AnimatedBuilder(
              animation: motion,
              builder: (context, _) {
                final pos = location;
                final phase = from == to ? motion.value : pos % 1;
                final lift = 4 * phase * (1 - phase);
                final point = trail.at(pos);
                final x = point.dx;
                final y = point.dy - 12 - lift * frogSize * .29;
                return Positioned(
                  left: x - frogSize / 2,
                  top: y - frogSize * .91,
                  width: frogSize,
                  height: frogSize,
                  child: IgnorePointer(
                    ignoring: motion.isAnimating,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              frogSize * .12,
                              0,
                              frogSize * .12,
                              frogSize * .09,
                            ),
                            child: Semantics(
                              button: true,
                              label: 'Chào ${widget.pet.name}, chặng ${to + 1}',
                              child: GestureDetector(
                                key: const ValueKey('journey-frog'),
                                behavior: HitTestBehavior.opaque,
                                onTap: greet,
                              ),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: Transform.rotate(
                            angle: from == to
                                ? 0
                                : .12 * math.sin(phase * math.pi * 2),
                            child: Frog(
                              widget.pet.hat,
                              size: frogSize,
                              lift: lift,
                              mood: finished && mood == FrogMood.smile
                                  ? FrogMood.joy
                                  : mood,
                            ),
                          ),
                        ),
                        if (mood == FrogMood.joy || finished) ...[
                          Positioned(
                            top: 16 - lift * 9,
                            left: 0,
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 22,
                              color: Color(0xffffe44d),
                            ),
                          ),
                          Positioned(
                            top: 8 - lift * 7,
                            right: 4,
                            child: const Icon(
                              Icons.star_rounded,
                              size: 19,
                              color: Color(0xffffb01b),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
            if (beside)
              Positioned(
                left: left ? stop.dx + frogSize * .54 : 12,
                right: left ? 12 : size.width - stop.dx + frogSize * .54,
                top: stop.dy - 83,
                height: 166,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: left
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: SizedBox(width: bubbleWidth, child: bubble),
                ),
              ),
            if (celebration > 0 && !reduced)
              Positioned.fill(
                child: IgnorePointer(
                  child: MilestoneBurst(
                    key: ValueKey(celebration),
                    delay: (motion.duration ?? Duration.zero) * .8,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      );
      if (beside) return map;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          map,
          Padding(padding: const EdgeInsets.all(14), child: bubble),
        ],
      );
    },
  );
}

/// Share the very same cubic segments between the painted path and the hops.
class _Trail {
  _Trail(this.size, int count, {required bool beside}) {
    for (var i = 0; i < count; i++) {
      final fraction = i / math.max(1, count - 1);
      final p = Offset(
        size.width *
            (beside ? (i.isEven ? .235 : .765) : (i.isEven ? .325 : .68)),
        beside
            ? size.height - 90 - (size.height - 216) * fraction
            : size.height * (.89 - .505 * fraction),
      );
      if (stops.isNotEmpty) {
        final prev = stops.last;
        final mid = (p.dy + prev.dy) / 2;
        final bend = (p.dx - prev.dx) * .30;
        final curve = Path()
          ..moveTo(prev.dx, prev.dy)
          ..cubicTo(prev.dx - bend, mid, p.dx + bend, mid, p.dx, p.dy);
        segments.add(curve.computeMetrics().single);
        road.extendWithPath(curve, Offset.zero);
      } else {
        road.moveTo(size.width * .48, size.height + 36);
        road.quadraticBezierTo(size.width * .49, size.height * .94, p.dx, p.dy);
      }
      stops.add(p);
    }
  }
  final Size size;
  final road = Path();
  final stops = <Offset>[];
  final segments = <PathMetric>[];

  Offset at(double pos) {
    final i = pos.floor();
    if (i >= segments.length || i == pos) return stops[i];
    final metric = segments[i];
    return metric.getTangentForOffset((pos - i) * metric.length)!.position;
  }
}

class _Road extends CustomPainter {
  const _Road(this.trail);
  final _Trail trail;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final width = size.width * .089;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      trail.road,
      paint
        ..strokeWidth = width + 5
        ..color = const Color(0xffdab668),
    );
    canvas.drawPath(
      trail.road,
      paint
        ..strokeWidth = width
        ..color = const Color(0xffffdfa0),
    );
    canvas.drawPath(
      trail.road,
      paint
        ..strokeWidth = width * .74
        ..color = const Color(0xffffeab4),
    );
    for (final segment in trail.segments) {
      for (double d = 42; d < segment.length - 32; d += 17) {
        final spot = segment.getTangentForOffset(d)!.position;
        canvas.drawCircle(spot, 2.6, Paint()..color = const Color(0xffdda454));
      }
    }
  }

  @override
  bool shouldRepaint(_Road old) =>
      old.trail.size != trail.size ||
      old.trail.stops.length != trail.stops.length;
}

class _Stone extends StatelessWidget {
  const _Stone({
    super.key,
    required this.number,
    required this.pattern,
    required this.selected,
    required this.stage,
    required this.onTap,
  });
  final int number;
  final String pattern;
  final bool selected;
  final JourneyStatus stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = stage == JourneyStatus.done;
    final started = stage == JourneyStatus.active;
    final color = selected
        ? const Color(0xffffb93f)
        : done
        ? const Color(0xffabe376)
        : const Color(0xfffff7d9);
    return Semantics(
      button: true,
      selected: selected,
      label:
          'Chặng $number, $pattern, ${done
              ? "đã hoàn thành"
              : started
              ? "đang học"
              : "chưa học"}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 60,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.elliptical(32, 22)),
                border: Border.all(color: Colors.white, width: 2.5),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, .32)!, color],
                ),
                boxShadow: [
                  if (selected)
                    const BoxShadow(
                      color: Color(0xeffff69e),
                      blurRadius: 12,
                      spreadRadius: 6,
                    ),
                  const BoxShadow(
                    color: Color(0x553f3d13),
                    blurRadius: 5,
                    offset: Offset(0, 9),
                  ),
                  BoxShadow(
                    color: done && !selected
                        ? const Color(0xff62994c)
                        : const Color(0xffc28a42),
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: ExcludeSemantics(
                child: Text(
                  '$number',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 21,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Color(0xff663511),
                  ),
                ),
              ),
            ),
            if (done || started)
              Positioned(
                right: -3,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? const Color(0xff278344)
                        : const Color(0xff2676aa),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      done ? Icons.check_rounded : Icons.edit_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
