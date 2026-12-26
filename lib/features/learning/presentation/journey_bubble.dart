import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/journey.dart';

class JourneyBubble extends StatelessWidget {
  const JourneyBubble({
    super.key,
    required this.chapter,
    required this.number,
    required this.petName,
    required this.beside,
    required this.frogOnLeft,
    required this.onStart,
    required this.onDetails,
  });

  final JourneyChapter chapter;
  final int number;
  final String petName;
  final bool beside, frogOnLeft;
  final VoidCallback onStart, onDetails;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final action = switch (chapter.status) {
      JourneyStatus.fresh => 'Bắt đầu học',
      JourneyStatus.done => 'Luyện lại',
      _ => 'Học tiếp',
    };
    final side = frogOnLeft ? -1.0 : 1.0;
    final anchor = beside ? Alignment(side, -.51) : Alignment(side * .4, -1);
    final surface = colors.surface;
    final pattern = Text(
      chapter.next.point.pattern,
      locale: const Locale('ja'),
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Colors.white,
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w800,
      ),
    );
    final content = Semantics(
      container: true,
      liveRegion: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: anchor,
                child: Transform.translate(
                  offset: beside ? Offset(side * 8, 0) : const Offset(0, -8),
                  child: Transform.rotate(
                    angle: math.pi / 4,
                    child: ColoredBox(
                      color: surface,
                      child: const SizedBox.square(dimension: 16),
                    ),
                  ),
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3833280d),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const ValueKey('journey-details'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: onDetails,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DefaultTextStyle(
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 12,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    petName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Text(' · '),
                                Text('Chặng $number'),
                                if (chapter.completed > 0)
                                  Text(
                                    ' · ${chapter.completed}/${chapter.lessons.length}',
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            chapter.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 14,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 5,
                              children: [
                                Icon(
                                  Icons.menu_book_rounded,
                                  size: 17,
                                  color: colors.primary,
                                ),
                                Text(
                                  'Xem ${chapter.lessons.length} bài',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: colors.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  LinearProgressIndicator(
                    value: chapter.completed / chapter.lessons.length,
                    semanticsLabel:
                        'Đã xong ${chapter.completed} trên ${chapter.lessons.length} bài',
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 6),
                  FilledButton(
                    key: const ValueKey('journey-start'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffc64337),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    onPressed: onStart,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(action, textAlign: TextAlign.center),
                        if (beside)
                          FittedBox(fit: BoxFit.scaleDown, child: pattern)
                        else
                          pattern,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: .84, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutBack,
      child: content,
      builder: (_, scale, child) =>
          Transform.scale(scale: scale, alignment: anchor, child: child),
    );
  }
}
