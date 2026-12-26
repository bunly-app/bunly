import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../grammar/domain/sample_audio.dart';
import '../domain/echo.dart';
import 'frog_coach.dart';

class EchoButton extends StatelessWidget {
  const EchoButton(
    this.sentence,
    this.translation, {
    super.key,
    this.compact = false,
  });
  final String sentence, translation;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !sampleAudio.containsKey(sentence)) {
      return const SizedBox.shrink();
    }
    void open() {
      FocusScope.of(context).unfocus();
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => EchoSheet(sentence, translation),
      );
    }

    const icon = Icon(Icons.graphic_eq_rounded);
    return compact
        ? IconButton(tooltip: 'Luyện nói theo', onPressed: open, icon: icon)
        : TextButton.icon(
            onPressed: open,
            icon: icon,
            label: const Text('Luyện nói theo'),
          );
  }
}

class EchoSheet extends ConsumerStatefulWidget {
  const EchoSheet(this.sentence, this.translation, {super.key});
  final String sentence, translation;
  @override
  ConsumerState<EchoSheet> createState() => _EchoSheetState();
}

class _EchoSheetState extends ConsumerState<EchoSheet>
    with WidgetsBindingObserver {
  late final PracticeEcho practice;
  late final ListenToSample player;
  Timer? timer;
  int epoch = 0;
  Take take = const Take(TakeMode.empty);
  final levels = <int>[];
  bool pending = false, model = false, slow = false;
  String? note;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    practice = ref.read(practiceEchoProvider);
    player = ref.read(listenToSampleProvider);
  }

  void clean() {
    epoch++;
    timer?.cancel();
    unawaited(practice(TakeAction.clear));
    unawaited(player.stop(this));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clean();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || !mounted) return;
    clean();
    setState(() {
      take = const Take(TakeMode.empty);
      levels.clear();
      pending = model = false;
      note = 'Chạm Thu câu khi bạn sẵn sàng.';
    });
  }

  Future<void> listen({bool compare = false}) async {
    if (take.busy || pending) return;
    final version = ++epoch;
    if (model) {
      setState(() => model = false);
      await player.stop(this);
      return;
    }
    setState(() {
      model = true;
      note = null;
    });
    final ok = await player.play(this, widget.sentence, slow: slow);
    if (mounted && version == epoch) {
      setState(() {
        model = false;
        if (ok == false) note = 'Không phát được câu mẫu.';
      });
      if (compare && ok == true && take.recorded) await run(TakeAction.replay);
    }
  }

  Future<void> run(TakeAction action) async {
    if (pending || model) return;
    timer?.cancel();
    final version = ++epoch;
    final before = take;
    if (action != TakeAction.state) setState(() => pending = true);
    final result = await practice(action);
    if (!mounted || epoch != version) return;
    setState(() {
      pending = false;
      take = result;
      if (action == TakeAction.start || action == TakeAction.clear) {
        levels.clear();
      }
      if (result.mode == TakeMode.recording) {
        levels.add(result.peak);
        if (levels.length > 100) levels.removeAt(0);
      }
      note = switch (result.mode) {
        TakeMode.permission => 'Sau khi cấp quyền, chạm Thu câu lần nữa.',
        TakeMode.failed =>
          'Chưa dùng được mic hoặc loa. Kiểm tra quyền micro và thử lại.',
        TakeMode.empty when before.mode == TakeMode.recording =>
          'Câu quá ngắn. Hãy thử lại.',
        TakeMode.ready when levels.isNotEmpty && levels.every((v) => v < 150) =>
          'Âm lượng thấp. Thử nói gần mic hơn.',
        _ => null,
      };
    });
    if (result.busy) {
      timer = Timer(
        const Duration(milliseconds: 100),
        () => run(TakeAction.state),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final active = take.busy, recording = take.mode == TakeMode.recording;
    final seconds = (take.milliseconds / 1000).toStringAsFixed(1);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CoachAvatar(),
                Expanded(
                  child: Text(
                    'Luyện nói theo',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.sentence,
              locale: const Locale('ja'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 8),
            Text(widget.translation, textAlign: TextAlign.center),
            if (ref.watch(samplePackProvider)) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton.icon(
                    onPressed: active || pending ? null : () => listen(),
                    icon: Icon(model ? Icons.stop : Icons.volume_up_outlined),
                    label: Text(model ? 'Dừng câu mẫu' : 'Nghe câu mẫu'),
                  ),
                  FilterChip(
                    label: const Text('0,75×'),
                    selected: slow,
                    onSelected: active || pending || model
                        ? null
                        : (v) => setState(() => slow = v),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 15),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 66,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _Meter(List.of(levels), colors),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    recording
                        ? 'Đang thu · $seconds / 10 s'
                        : take.recorded
                        ? 'Giọng của bạn · $seconds s'
                        : 'Thu tối đa 10 giây',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            if (note != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(note!, textAlign: TextAlign.center),
                ),
              ),
            const SizedBox(height: 16),
            if (active)
              FilledButton.icon(
                onPressed: pending ? null : () => run(TakeAction.stop),
                icon: const Icon(Icons.stop_rounded),
                label: Text(recording ? 'Dừng thu' : 'Dừng phát'),
              )
            else if (take.recorded) ...[
              FilledButton.icon(
                onPressed: pending || model
                    ? null
                    : () => run(TakeAction.replay),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Nghe giọng mình'),
              ),
              if (ref.watch(samplePackProvider)) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: pending || model
                      ? null
                      : () => listen(compare: true),
                  icon: const Icon(Icons.compare_arrows_rounded),
                  label: const Text('Nghe mẫu rồi nghe mình'),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: pending || model
                        ? null
                        : () => run(TakeAction.start),
                    icon: const Icon(Icons.replay),
                    label: const Text('Thu lại'),
                  ),
                  TextButton(
                    onPressed: pending ? null : () => run(TakeAction.clear),
                    child: const Text('Xóa bản thu'),
                  ),
                ],
              ),
            ] else
              FilledButton.icon(
                onPressed: pending || model
                    ? null
                    : () => run(TakeAction.start),
                icon: const Icon(Icons.mic_none),
                label: const Text('Thu câu'),
              ),
            const SizedBox(height: 10),
            Text(
              'Chỉ để bạn tự so sánh. Bản thu được xóa khi đóng hoặc rời ứng dụng.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Meter extends CustomPainter {
  const _Meter(this.levels, this.colors);
  final List<int> levels;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final bar = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final count = math.max<int>(1, (size.width / 6).floor());
    for (var i = 0; i < count; i++) {
      final idx = i + math.max<int>(0, levels.length - count);
      final on = idx < levels.length;
      final value = on ? math.sqrt(levels[idx] / 32768) : 0.0;
      final h = math.max(1.0, (size.height / 2 - 2) * value);
      final x = (i + .5) * size.width / count;
      bar.color = on ? colors.primary : colors.outlineVariant;
      canvas.drawLine(
        Offset(x, size.height / 2 - h),
        Offset(x, size.height / 2 + h),
        bar,
      );
    }
  }

  @override
  bool shouldRepaint(_Meter old) =>
      !listEquals(levels, old.levels) || colors != old.colors;
}
