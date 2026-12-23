import 'dart:math';
import 'package:flutter/material.dart';

import '../domain/grammar_point.dart';
import '../domain/study_examples.dart';
import 'listen_button.dart';
import '../../practice/presentation/echo_sheet.dart';
import '../../practice/presentation/frog_coach.dart';

class RecallButton extends StatelessWidget {
  const RecallButton(this.points, {super.key});
  final List<GrammarPoint> points;
  @override
  Widget build(BuildContext context) {
    final deck = points.where((p) => studyExamples(p).isNotEmpty).toList();
    if (deck.isEmpty) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => RecallScreen(deck)),
      ),
      icon: const Icon(Icons.style_outlined),
      label: Text('Lật thẻ · ${min(deck.length, 5)} mẫu'),
    );
  }
}

class RecallScreen extends StatefulWidget {
  const RecallScreen(this.points, {super.key});
  final List<GrammarPoint> points;
  @override
  State<RecallScreen> createState() => _RecallScreenState();
}

class _RecallScreenState extends State<RecallScreen> {
  final cards = <({GrammarPoint point, GrammarExample example})>[];
  final missed = <GrammarPoint>[];
  bool shown = false;
  bool? lastRemembered;
  int index = 0;

  @override
  void initState() {
    super.initState();
    start(widget.points);
  }

  void start(List<GrammarPoint> source) {
    final deck = source.toList()..shuffle();
    missed.clear();
    cards.clear();
    for (final p in deck.take(5)) {
      final examples = studyExamples(p)..shuffle();
      cards.add((point: p, example: examples.first));
    }
    index = 0;
    lastRemembered = null;
    shown = false;
  }

  void grade(bool remembered) {
    if (!shown || index >= cards.length) return;
    setState(() {
      lastRemembered = remembered;
      if (!remembered) missed.add(cards[index].point);
      index++;
      shown = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final card = index < cards.length ? cards[index] : null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 360);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lật thẻ'),
        actions: [
          if (card != null && lastRemembered == null) const CoachAvatar(),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (card != null) ...[
                    Text(
                      '${card.point.level}   ·   ${index + 1} / ${cards.length}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: index / cards.length,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    if (lastRemembered case final remembered?)
                      FrogCoach(
                        remembered
                            ? 'Nhớ được rồi! Thử thẻ tiếp theo nhé.'
                            : 'Không sao, lát nữa mình ôn lại thẻ đó nhé!',
                        key: ValueKey(('reaction', index)),
                        tone: remembered ? CoachTone.correct : CoachTone.hint,
                      )
                    else
                      const SizedBox(height: 24),
                    TweenAnimationBuilder<double>(
                      key: ValueKey(index),
                      duration: duration,
                      tween: Tween(begin: 0, end: shown ? 1 : 0),
                      builder: (_, v, _) {
                        final back = v >= .5;
                        final ink = back
                            ? colors.onSecondaryContainer
                            : colors.onPrimaryContainer;
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .001)
                            ..rotateY(pi * (back ? v - 1 : v)),
                          child: Material(
                            borderRadius: BorderRadius.circular(24),
                            color: back
                                ? colors.secondaryContainer
                                : colors.primaryContainer,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: () => setState(() => shown = !shown),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 240,
                                ),
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      back
                                          ? card.point.pattern
                                          : 'Câu này nghĩa là gì?',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(color: ink),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      card.example.japanese,
                                      locale: const Locale('ja'),
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            color: ink,
                                            height: 1.55,
                                            fontWeight: FontWeight.bold,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                    if (back) ...[
                                      const SizedBox(height: 16),
                                      Text(
                                        card.example.vietnamese,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(color: ink),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    ListenButton(card.example.japanese, expanded: true),
                    if (shown) ...[
                      const SizedBox(height: 6),
                      EchoButton(
                        card.example.japanese,
                        card.example.vietnamese,
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (!shown)
                      FilledButton(
                        onPressed: () => setState(() => shown = true),
                        child: const Text('Xem nghĩa'),
                      )
                    else ...[
                      FilledButton(
                        onPressed: () => grade(true),
                        child: const Text('Đã nhớ'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => grade(false),
                        child: const Text('Ôn lại cuối lượt'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Tự đánh giá · Không thay đổi lịch ôn',
                      textAlign: TextAlign.center,
                    ),
                  ] else ...[
                    FrogCoach(
                      missed.isEmpty
                          ? 'Bạn đã nhớ cả lượt thẻ!'
                          : 'Xong một lượt! Mình ôn lại những thẻ khó nhé.',
                      tone: CoachTone.finish,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Bạn nhớ ${cards.length - missed.length}/${cards.length} mẫu',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (missed.isNotEmpty) ...[
                      FilledButton(
                        onPressed: () => setState(() => start(missed)),
                        child: Text('Ôn lại ${missed.length} mẫu'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton(
                      onPressed: () => setState(() => start(widget.points)),
                      child: const Text('Trộn thẻ mới'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Xong'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
