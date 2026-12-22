import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:bunly/app/providers.dart';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/features/grammar/data/grammar_mapper.dart';
import 'package:bunly/features/grammar/domain/sample_audio.dart';
import 'package:bunly/features/grammar/domain/study_examples.dart';
import 'package:bunly/features/grammar/presentation/recall_screen.dart';
import 'package:bunly/features/practice/domain/dialogue.dart';
import 'package:bunly/features/practice/presentation/dialogue_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Mic implements OfflineMicrophone {
  _Mic(this.locales);
  final Set<String> locales;
  final called = <String>[];
  final held = Completer<String?>();
  bool wait = false, cancelled = false;
  @override
  Future<bool> installed(String locale) async => locales.contains(locale);
  @override
  Future<String?> listen(String locale) async {
    called.add(locale);
    if (wait) return held.future;
    return locale == 'vi-VN' ? 'Đến Phú Sĩ' : '富士山へ行きます';
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
  }
}

class _Player implements SamplePlayer {
  final calls = <String>[];
  final first = Completer<bool>();
  @override
  Future<bool> play(String clip) async {
    calls.add(clip);
    if (calls.length == 1) return first.future;
    return true;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }
}

Future<void> press(WidgetTester t, String text) async {
  final target = find.text(text);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 8,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, _Mic mic) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [speakTurnProvider.overrideWithValue(SpeakTurn(mic))],
      child: const MaterialApp(home: DialogueScreen()),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'flashcard uses readable foreground on both sides in $brightness',
      (t) async {
        final theme = bunlyTheme(brightness);
        final point = grammarFromJson(
          (jsonDecode(File('assets/data/grammar.json').readAsStringSync())
                  as List)
              .first,
        );
        await t.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: theme, home: RecallScreen([point])),
          ),
        );
        await t.pumpAndSettle();
        final colors = theme.colorScheme;
        void contrast(String text, Color bg) {
          final ink = t.widget<Text>(find.text(text)).style!.color!;
          final values = [ink.computeLuminance(), bg.computeLuminance()]
            ..sort();
          expect(
            (values.last + .05) / (values.first + .05),
            greaterThanOrEqualTo(4.5),
          );
        }

        contrast('Câu này nghĩa là gì?', colors.primaryContainer);
        await press(t, 'Xem nghĩa');
        contrast(point.pattern, colors.secondaryContainer);
      },
    );
  }
  testWidgets(
    'dialogues at 200% on a small device expose the retry and answer controls',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: DialogueScreen(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await press(t, 'Trả lời');
      await press(t, 'Xem câu mẫu');
      expect(find.text(Dialogue.trip.turns.first.sample), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('reading aloud is opt-in and uses only the scripted new line', (
    t,
  ) async {
    final player = _Player();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          samplePackProvider.overrideWithValue(true),
          listenToSampleProvider.overrideWithValue(ListenToSample(player)),
        ],
        child: const MaterialApp(home: DialogueScreen()),
      ),
    );
    await t.pumpAndSettle();
    expect(player.calls, isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.tap(find.byTooltip('Tự đọc câu mới'));
    await t.pumpAndSettle();
    expect(player.calls, [sampleAudio[Dialogue.trip.turns.first.prompt]]);
    player.first.complete(true);
    await t.pumpAndSettle();
    await press(t, 'Hẹn xem phim');
    expect(player.calls.last, sampleAudio[Dialogue.cinema.turns.first.prompt]);
  });
  final points =
      (jsonDecode(File('assets/data/grammar.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .map(grammarFromJson)
          .toList();
  test('catalog, prompts and answers have valid optional recording IDs', () {
    final lines = <String>{};
    for (final p in points) {
      final examples = studyExamples(p);
      expect(examples.map((e) => e.japanese).toSet().length, examples.length);
      lines.addAll(examples.map((e) => e.japanese));
    }
    for (final scene in Dialogue.values) {
      lines.add(scene.ending);
      for (final turn in scene.turns) {
        lines.addAll([turn.prompt, turn.sample]);
        expect(turn.check(turn.sample), isNull, reason: turn.sample);
        expect(turn.check(''), isNotNull);
        for (final alternate in turn.variants) {
          expect(turn.check(alternate), isNull);
        }
      }
    }
    expect(lines.difference(sampleAudio.keys.toSet()), isEmpty);
    for (final name in sampleAudio.values) {
      expect(name, matches(RegExp(r'^bunly_[a-z0-9_]{1,40}$')));
      if (const bool.fromEnvironment('BUNLY_SAMPLE_PACK')) {
        expect(
          File('android/app/src/main/res/raw/$name.mp3').lengthSync(),
          greaterThan(1000),
        );
      }
    }
    expect(Dialogue.museum.turns.first.check('写真を撮ってください。'), contains('nhờ'));
    expect(Dialogue.trip.turns[1].check('電車へ行きます。'), contains('で'));
  });
  test(
    'private strings are never sent to audio and stale owners cannot stop a new clip',
    () async {
      final player = _Player(), a = Object(), b = Object();
      final use = ListenToSample(player);
      expect(await use.play(a, '私の秘密'), false);
      expect(player.calls, isEmpty);
      final first = use.play(a, sampleAudio.keys.first);
      final second = use.play(b, sampleAudio.keys.last);
      await use.stop(a);
      player.first.complete(true);
      expect(await first, isNull);
      expect(await second, true);
      expect(player.calls, [sampleAudio.values.first, sampleAudio.values.last]);
    },
  );
  testWidgets('typing and tiles work without any mic or network', (t) async {
    final mic = _Mic({});
    await _show(t, mic);
    expect(find.text('Đáp tiếng Nhật'), findsNothing);
    expect(find.text('Nói ý tiếng Việt'), findsNothing);
    for (final turn in Dialogue.trip.turns) {
      for (final part in turn.pieces) {
        await press(t, part);
      }
      await press(t, 'Trả lời');
    }
    expect(find.text('Đã đáp đủ 3 lượt'), findsOneWidget);
    expect(mic.called, isEmpty);
    await press(t, 'Tình huống tiếp theo');
    expect(find.text(Dialogue.cinema.turns.first.prompt), findsOneWidget);
  });
  testWidgets(
    'local Vietnamese hint and Japanese draft require separate taps and explicit submit',
    (t) async {
      final mic = _Mic({'vi-VN', 'ja-JP'});
      await _show(t, mic);
      expect(mic.called, isEmpty);
      await press(t, 'Nói ý tiếng Việt');
      expect(find.textContaining('Đặt へ'), findsOneWidget);
      await press(t, 'Đáp tiếng Nhật');
      expect(mic.called, ['vi-VN', 'ja-JP']);
      expect(find.text('富士山へ行きます'), findsOneWidget);
      await press(t, 'Trả lời');
      expect(find.text(Dialogue.trip.turns[1].prompt), findsOneWidget);
    },
  );
  testWidgets('one locale only, ignore transcript after cancelling mic', (
    t,
  ) async {
    final mic = _Mic({'ja-JP'})..wait = true;
    await _show(t, mic);
    expect(find.text('Nói ý tiếng Việt'), findsNothing);
    await press(t, 'Đáp tiếng Nhật');
    await press(t, 'Dừng nghe mic');
    mic.held.complete('秘密');
    await t.pumpAndSettle();
    expect(mic.cancelled, true);
    expect(find.text('秘密'), findsNothing);
  });
  testWidgets('flip a selected pattern, repeat only misses and finish', (
    t,
  ) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: RecallScreen(points.take(2).toList())),
      ),
    );
    await press(t, 'Xem nghĩa');
    await press(t, 'Ôn lại cuối lượt');
    await press(t, 'Xem nghĩa');
    await press(t, 'Đã nhớ');
    expect(find.text('Bạn nhớ 1/2 mẫu'), findsOneWidget);
    await press(t, 'Ôn lại 1 mẫu');
    await press(t, 'Xem nghĩa');
    await press(t, 'Đã nhớ');
    expect(find.text('Bạn nhớ 1/1 mẫu'), findsOneWidget);
  });
}
