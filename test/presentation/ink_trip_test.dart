import 'dart:math';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/features/practice/domain/ink_trip.dart';
import 'package:bunly/features/practice/presentation/ink_trip_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stroke matching works across scale, spacing and sampling density', () {
    const read = ReadTripInk();
    for (final stop in TripStop.values) {
      expect(read(stop.guide), stop);
      expect(
        read([
          for (final stroke in stop.guide)
            [for (final p in stroke) Point(10 + p.x * .68, 5 + p.y * .78)],
        ]),
        stop,
      );
    }
    expect(
      read(const [
        [Point(20, 60), Point(45, 30), Point(80, 62)],
      ]),
      TripStop.direction,
    );
    expect(
      read(const [
        [Point(20, 70), Point(70, 10)],
      ]),
      isNull,
    );
    expect(
      read(const [
        [Point(20, 40), Point(20, 40), Point(80, 40)],
      ]),
      isNull,
    );
    expect(
      read(const [
        [Point(60, 60)],
      ]),
      isNull,
    );
    expect(
      read(const [
        [Point(20, 30), Point(70, 70), Point(30, 30), Point(70, 70)],
      ]),
      isNull,
    );
    expect(read([TripStop.transport.guide.first]), isNull);
    expect(
      read([TripStop.transport.guide.first, TripStop.transport.guide[1]]),
      isNull,
    );
    expect(read(const []), isNull);
  });
  Future<void> open(
    WidgetTester t, {
    double scale = 1,
    bool reduced = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(scale == 1 ? 360 : 320, scale == 1 ? 740 : 640);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: bunlyTheme(reduced ? Brightness.dark : Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduced,
            ),
            child: const InkTripScreen(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(
      f,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('three handwritten stages, undo, motion and replay', (t) async {
    await open(t);
    final pad = find.byKey(const ValueKey('trip-ink'));
    for (final stop in TripStop.values) {
      await t.ensureVisible(pad);
      await t.pumpAndSettle();
      final box = t.getRect(pad);
      if (stop == TripStop.direction) {
        await t.tap(pad);
        await t.pump();
        await press(t, find.byTooltip('Hoàn tác'));
      }
      Offset pixel(InkPoint p) =>
          box.topLeft + Offset(p.x, p.y) * box.width / 100;
      for (final stroke in stop.guide) {
        final g = await t.startGesture(pixel(stroke.first));
        for (final p in stroke.skip(1)) {
          await g.moveTo(pixel(p));
          await t.pump(const Duration(milliseconds: 12));
        }
        await g.up();
        await t.pump();
      }
      await press(t, find.text('Kiểm tra nét viết'));
      expect(find.byKey(ValueKey(stop)), findsOneWidget);
      expect(find.text(stop.explanation), findsOneWidget);
      if (stop != TripStop.photo) await press(t, find.text('Chặng tiếp theo'));
    }
    expect(find.textContaining('3/3'), findsOneWidget);
    await press(t, find.text('Đi lại từ đầu'));
    expect(find.text('1 / 3'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('large text, reduced motion, corrections and hints', (t) async {
    await open(t, scale: 2, reduced: true);
    await press(t, find.text('で'));
    expect(find.text('Cùng xem lại trợ từ nhé!'), findsOneWidget);
    expect(find.textContaining('Phú Sĩ là điểm đến'), findsOneWidget);
    await press(t, find.text('へ'));
    expect(find.text('Xem lại chuyển động'), findsNothing);
    await press(t, find.text('Chặng tiếp theo'));
    await press(t, find.text('Hiện nét mẫu'));
    await press(t, find.text('で'));
    await press(t, find.text('Chặng tiếp theo'));
    await press(t, find.text('の'));
    await t.scrollUntilVisible(
      find.textContaining('1/3'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1/3'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
