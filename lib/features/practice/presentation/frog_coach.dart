import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../learning/presentation/milestone_burst.dart';
import '../../settings/domain/companion.dart';
import '../../settings/presentation/frog.dart';

enum CoachTone {
  prompt(FrogMood.smile),
  correct(FrogMood.joy),
  retry(FrogMood.love),
  hint(FrogMood.wink),
  finish(FrogMood.joy);

  const CoachTone(this.mood);
  final FrogMood mood;
}

class CoachAvatar extends ConsumerWidget {
  const CoachAvatar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(companionProvider).asData?.value ?? const Companion();
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Frog(pet.hat, size: 48, mood: FrogMood.smile),
    );
  }
}

class FrogCoach extends ConsumerWidget {
  const FrogCoach(
    this.text, {
    super.key,
    this.tone = CoachTone.prompt,
    this.detail,
  });
  final String text;
  final CoachTone tone;
  final String? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(companionProvider).asData?.value ?? const Companion();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final supportive = tone == CoachTone.retry;
    final success = tone == CoachTone.correct || tone == CoachTone.finish;
    final bubble = supportive
        ? Color.alphaBlend(
            const Color(0x25ffab62),
            colors.surfaceContainerLowest,
          )
        : success
        ? colors.secondaryContainer
        : colors.surfaceContainerHigh;
    final line = Semantics(
      liveRegion: tone != CoachTone.prompt,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
        child: Row(
          children: [
            _Reaction(pet.hat, tone, key: ValueKey((tone, text, detail))),
            const SizedBox(width: 10),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bubble,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                    topLeft: Radius.circular(18),
                    bottomLeft: Radius.circular(4),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pet.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (detail != null) ...[
                        const SizedBox(height: 4),
                        Text(detail!, style: theme.textTheme.bodyMedium),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return tone == CoachTone.finish ? MilestoneBurst(child: line) : line;
  }
}

class _Reaction extends StatelessWidget {
  const _Reaction(this.hat, this.tone, {super.key});
  final Headwear hat;
  final CoachTone tone;

  @override
  Widget build(BuildContext context) {
    final happy = tone == CoachTone.correct || tone == CoachTone.finish;
    final size = tone == CoachTone.finish ? 92.0 : 68.0;
    if (MediaQuery.disableAnimationsOf(context) || tone == CoachTone.prompt) {
      return Frog(hat, size: size, mood: tone.mood);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: tone == CoachTone.finish ? 930 : 520),
      builder: (_, t, _) {
        final phase = (t * (tone == CoachTone.finish ? 2 : 1)) % 1;
        final hop = happy ? 4 * phase * (1 - phase) : 0.0;
        final tilt = happy ? 0.0 : .14 * math.sin(t * math.pi * 2);
        return Transform.translate(
          offset: Offset(0, -9 * hop),
          child: Transform.rotate(
            angle: tilt,
            child: Frog(hat, size: size, mood: tone.mood, lift: hop),
          ),
        );
      },
    );
  }
}
