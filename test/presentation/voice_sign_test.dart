import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bunly/app/providers.dart';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/features/grammar/domain/sample_audio.dart';
import 'package:bunly/features/ocr/domain/sign_reading.dart';
import 'package:bunly/features/ocr/domain/ocr_draft.dart';
import 'package:bunly/features/ocr/presentation/region_screen.dart';
import 'package:bunly/features/ocr/presentation/sign_picker.dart';
import 'package:bunly/features/practice/domain/echo.dart';
import 'package:bunly/features/practice/presentation/echo_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Buffer implements VoiceBuffer {
  final log = <TakeAction>[];
  TakeMode start = TakeMode.recording;
  TakeMode mode = TakeMode.empty;
  @override
  Future<Take> apply(TakeAction action) async {
    log.add(action);
    mode = switch (action) {
      TakeAction.start => start,
      TakeAction.clear => TakeMode.empty,
      TakeAction.stop => TakeMode.ready,
      TakeAction.replay => TakeMode.playing,
      TakeAction.state => mode,
    };
    return Take(mode, milliseconds: 500, peak: 2900);
  }
}

class _Sample implements VariableSpeedPlayer {
  final requests = <String>[];
  final done = Completer<bool>();
  @override
  Future<bool> play(String clip) {
    requests.add(clip);
    return done.future;
  }

  @override
  Future<bool> playSlowly(String clip) {
    requests.add('slow $clip');
    return done.future;
  }

  @override
  Future<void> stop() async {
    if (!done.isCompleted) done.complete(false);
  }
}

Future<void> _open(WidgetTester t, _Buffer mic, _Sample sample) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        practiceEchoProvider.overrideWithValue(PracticeEcho(mic)),
        samplePackProvider.overrideWithValue(true),
        listenToSampleProvider.overrideWithValue(ListenToSample(sample)),
      ],
      child: MaterialApp(
        theme: bunlyTheme(Brightness.light),
        home: Scaffold(
          body: Center(child: EchoButton(sampleAudio.keys.first, 'Câu mẫu')),
        ),
      ),
    ),
  );
  await t.tap(find.text('Luyện nói theo'));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 80));
}

void main() {
  test(
    'line selection ignores Latin text, clips boxes and compensates small angles',
    () {
      final targets = japaneseTargets(const [
        OcrLine(text: 'private area', area: OcrArea(2, 30, 40, 60)),
        OcrLine(text: '駅', area: OcrArea(0, 1, 42, 40, angle: 8)),
        OcrLine(text: '私有地', area: OcrArea(10, 74, 102, 110, angle: 89)),
        OcrLine(text: 'あ', area: OcrArea(0, 0, 1, 1)),
        OcrLine(text: '次'),
      ], const Size(100, 100));
      expect(targets, hasLength(2));
      expect(targets.first.degrees, -8);
      expect(targets.first.box.topLeft, Offset.zero);
      expect(targets.last.box.bottomRight, const Offset(1, 1));
      expect(targets.last.degrees, 0);
    },
  );
  testWidgets(
    'capture requires tap and comparison waits for the slow reference',
    (t) async {
      final mic = _Buffer(), sample = _Sample();
      await _open(t, mic, sample);
      expect(mic.log, isEmpty);
      await _tap(t, 'Thu câu');
      await t.pump(const Duration(milliseconds: 200));
      await _tap(t, 'Dừng thu');
      await _tap(t, '0,75×');
      await _tap(t, 'Nghe mẫu rồi nghe mình');
      expect(sample.requests.single, 'slow ${sampleAudio.values.first}');
      expect(mic.log, isNot(contains(TakeAction.replay)));
      sample.done.complete(true);
      await t.pumpAndSettle();
      expect(mic.log, contains(TakeAction.replay));
      await _tap(t, 'Dừng phát');
      await _tap(t, 'Xóa bản thu');
      expect(mic.log.last, TakeAction.clear);
      expect(find.text('Thu câu'), findsOneWidget);
    },
  );
  testWidgets(
    'permission never auto-records, background and dismissal clear audio',
    (t) async {
      final mic = _Buffer()..start = TakeMode.permission;
      await _open(t, mic, _Sample());
      await _tap(t, 'Thu câu');
      expect(mic.log, [TakeAction.start]);
      expect(find.textContaining('Sau khi cấp quyền'), findsOneWidget);
      mic.start = TakeMode.recording;
      await _tap(t, 'Thu câu');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(mic.log.last, TakeAction.clear);
      expect(find.text('Thu câu'), findsOneWidget);
      await _tap(t, 'Thu câu');
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();
      expect(mic.log.last, TakeAction.clear);
    },
  );
  test(
    'sign distance accounts for edits and punctuation but ignores layout',
    () {
      expect(signDistance('東京', '東　京'), 0);
      expect(signDistance('ご遠慮ください。', 'ご遠慮\nください'), 1);
      expect(signDistance('電車', '電卓'), 1);
      expect(signDistance('電車', '新電車'), 1);
      expect(signDistance('東京', '山手線 東京 神田', withinPage: true), 0);
      expect(signDistance('東京', '東口と京都', withinPage: true), 1);
      expect(signDistance('東京', '', withinPage: true), 2);
      expect(signDistance('𠮟る', 'る'), 1);
      for (final photo in streetSigns) {
        expect(File(photo.asset).lengthSync(), greaterThan(100000));
      }
    },
  );
  testWidgets(
    'actual JPEG selection, inversion and 90 degree turn swap dimensions',
    (t) async {
      await t.runAsync(() async {
        final bytes = await File(streetSigns[1].asset).readAsBytes();
        final decoder = await ui.instantiateImageCodec(bytes);
        final img = (await decoder.getNextFrame()).image;
        decoder.dispose();
        final result = await renderRegion(
          img,
          const Rect.fromLTWH(.2, .55, .5, .25),
          contrast: false,
          negative: true,
          degrees: 90,
        );
        final codec = await ui.instantiateImageCodec(result);
        final out = (await codec.getNextFrame()).image;
        expect(out.height, 1790);
        expect(out.width, inInclusiveRange(1207, 1208));
        codec.dispose();
        out.dispose();
        img.dispose();
      });
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('comparison never replaces a failed reading with the reference', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: SignComparison(streetSigns.first, '東'))),
    );
    expect(find.text('Xem nội dung chuẩn trên biển'), findsOneWidget);
    expect(find.textContaining('lần sửa'), findsNothing);
    expect(find.text('東京'), findsNothing);
    await t.tap(find.byType(ExpansionTile));
    await t.pumpAndSettle();
    expect(find.text('東京'), findsOneWidget);
  });
}
