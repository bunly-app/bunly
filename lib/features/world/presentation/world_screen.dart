import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../practice/domain/tutor.dart';
import '../domain/world_choices.dart';
import '../../grammar/domain/sample_audio.dart';
import '../domain/ramen_visit.dart';
import 'world_scene.dart';
import '../domain/town_stop.dart';
import '../domain/town_journal.dart';
import 'journal_sheet.dart';

class WorldScreen extends ConsumerWidget {
  const WorldScreen({super.key, this.start = TownStop.ramen});
  final TownStop start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visit = ref.watch(worldVisitProvider);
    if (visit == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Hãy mở lại từ tài khoản đang học.')),
      );
    }
    return _Shop(key: ObjectKey(visit), visit: visit, start: start);
  }
}

class _Shop extends ConsumerStatefulWidget {
  const _Shop({super.key, required this.visit, required this.start});
  final TownStop start;
  final RamenVisit visit;
  @override
  ConsumerState<_Shop> createState() => _ShopState();
}

class _ShopState extends ConsumerState<_Shop> with WidgetsBindingObserver {
  late TownStop? nearby = widget.start;
  TownStop get stop => nearby ?? TownStop.ramen;
  late final SamplePlayer audio = ref.read(listenToSampleProvider).player;
  late List<String> options;
  String? playing, wrong, selected;
  int generation = 0;
  bool failedAudio = false;

  void silence() {
    generation++;
    if (playing != null) {
      playing = null;
      audio.stop().catchError((Object _) {});
    }
  }

  Future<void> speak(String line) async {
    if (!active || !talking) return;
    final token = ++generation;
    setState(() {
      playing = line;
      failedAudio = false;
    });
    var ok = false;
    try {
      ok = await audio.play(stop.clip(line));
    } on Exception {
      // Missing private pack or unavailable native player.
    }
    if (mounted && generation == token) {
      setState(() {
        playing = null;
        failedAudio = !ok;
      });
    }
  }

  Widget speaker(String line, String label) => IconButton(
    tooltip: playing == line ? 'Dừng đọc' : label,
    onPressed: () {
      if (playing == line) {
        setState(silence);
      } else {
        speak(line);
      }
    },
    icon: Icon(
      playing == line ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
    ),
  );
  bool busy = false, talking = false, active = true, served = false;
  var scene = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? SceneState.loading
      : SceneState.unavailable;
  String? feedback;
  bool unlocked = false;
  String? keepsake;
  (int, String)? route;
  TownStop? destination;

  Future<void> showJournal(TownJournal journal) async {
    final target = await showModalBottomSheet<TownStop>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => JournalSheet(journal: journal),
    );
    if (!mounted || target == null || talking) return;
    if (scene == SceneState.unavailable || nearby?.place == target.place) {
      setState(() => nearby = target);
      open(target);
    } else {
      setState(() {
        destination = target;
        route = ((route?.$1 ?? 0) + 1, target.place.name);
      });
    }
  }

  int hour = DateTime.now().hour, offset = 0;
  VisitOutcome? outcome;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    silence();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible != active) {
      if (!visible) silence();
      setState(() {
        active = visible;
        if (scene != SceneState.unavailable) scene = SceneState.loading;
      });
    }
  }

  void close() {
    if (busy) return;
    if (!talking) {
      Navigator.pop(context);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      talking = false;
      feedback = null;
      outcome = null;
      unlocked = false;
      keepsake = null;
      if (stop.scheduled || nearby == TownStop.festival) nearby = stop.place;
      silence();
      wrong = selected = null;
      failedAudio = false;
    });
  }

  void open([TownStop? target]) {
    if (nearby != null && !talking) {
      setState(() {
        nearby = target ?? nearby;
        talking = true;
        options = stop.choices..shuffle();
      });
      speak(stop.greeting);
    }
  }

  Future<void> answer(String input) async {
    if (busy || outcome != null) return;
    final visit = widget.visit.at(stop);
    if (visit.check(input) != TutorResult.correct) {
      setState(() {
        wrong = input;
        feedback = 'Chưa đúng ý. Thử một câu khác nhé.';
      });
      speak(input);
      return;
    }
    setState(() {
      busy = true;
      wrong = feedback = null;
    });
    try {
      final wasOpen = TownStop.festivalOpen(await visit.lesson.progress());
      final before = ref.read(worldJournalProvider).valueOrNull;
      final value = await visit.accept(input, assisted: true);
      if (before != null && !before.met(visit.stop)) {
        for (final trail in TownTrail.values) {
          if (trail.steps.any((s) => s.host == visit.stop.host) &&
              before.count(trail) == trail.steps.length - 1) {
            keepsake = trail.souvenir;
          }
        }
      }
      unlocked = !wasOpen && value == VisitOutcome.transferred;
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      outcome = value;
      selected = input;
      speak(stop.reply);
      ref.invalidate(worldJournalProvider);
      if (stop == TownStop.ramen) served = true;
      feedback = null;
      if (mounted) ref.invalidate(tutorProgressProvider);
    } catch (_) {
      if (mounted) {
        feedback = 'Chưa lưu được. Câu của bạn vẫn ở đây, hãy thử lại.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget conversation(BuildContext context) {
    final theme = Theme.of(context);
    final done = outcome;
    final bond = ref.watch(worldJournalProvider).valueOrNull?.bond(stop);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${stop.host}   ·   ${stop.unit.level}   /   ${stop.unit.pattern}${bond == null || bond == 'Chưa gặp' ? '' : '  ·  $bond'}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            speaker(
              done == null ? stop.greeting : stop.reply,
              'Nghe lại lời thoại',
            ),
            IconButton(
              onPressed: busy ? null : close,
              icon: const Icon(Icons.close),
              tooltip: 'Kết thúc trò chuyện',
            ),
          ],
        ),
        Text(
          done == null ? stop.greeting : stop.reply,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(switch (done) {
          null => stop.prompt.question,
          VisitOutcome.practice =>
            'Đúng rồi! Thử tự đặt câu trong tình huống mới nhé.',
          VisitOutcome.transferred when unlocked =>
            'Bạn đã tự dùng đúng ${stop.unit.pattern}. Đến Quảng trường gặp Aoi để ngắm hoa nhé!',
          VisitOutcome.transferred =>
            'Bạn đã tự dùng đúng ${stop.unit.pattern}. Tiến độ đã cập nhật trong Học.',
          VisitOutcome.replay =>
            'Chào mừng bạn trở lại! Bạn đã vận dụng được ${stop.unit.pattern}.',
        }),
        if (failedAudio) const Text('Không phát được giọng Nhật trên bản này.'),
        if (selected != null)
          Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(selected!)),
              speaker(selected!, 'Nghe câu đã chọn'),
            ],
          ),
        const SizedBox(height: 8),
        if (done != null && keepsake != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.redeem),
            title: Text('Đã nhận $keepsake'),
            subtitle: const Text('Xem lại trong Sổ phố'),
          ),
        if (done == null) ...[
          for (final (i, line) in options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: wrong == line
                    ? theme.colorScheme.errorContainer
                    : theme.colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: wrong == line
                        ? theme.colorScheme.error
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: busy ? null : () => answer(line),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
                            child: Row(
                              children: [
                                if (wrong == line)
                                  Icon(
                                    Icons.close,
                                    size: 18,
                                    color: theme.colorScheme.error,
                                  )
                                else
                                  Text(
                                    'ABC'[i],
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    line,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    speaker(line, 'Nghe đáp án ${'ABC'[i]}'),
                  ],
                ),
              ),
            ),
          if (feedback != null)
            Text(feedback!, style: TextStyle(color: theme.colorScheme.error)),
        ] else if (done == VisitOutcome.practice)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(stop.id),
            child: const Text('Học tiếp với Cốm'),
          )
        else
          FilledButton(
            onPressed: close,
            child: const Text('Tiếp tục khám phá'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(tutorProgressProvider).valueOrNull ?? {};
    final journal = ref.watch(worldJournalProvider);
    final festival = TownStop.festivalOpen(progress);
    final activity = stop.activity(hour);
    final checkpoint = progress[stop.id];
    final theme = Theme.of(context);
    final missing = scene == SceneState.unavailable;
    return PopScope(
      canPop: !talking,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && talking) close();
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surfaceContainer,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              return Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (!missing && active)
                          WorldScene(
                            onState: (s) => setState(() => scene = s),
                            onTap: (guest) =>
                                open(guest ? nearby?.guest : nearby?.place),
                            guest: stop == stop.place.guest,
                            festival: festival,
                            startPlace: stop.place.name,
                            route: route,
                            offset: offset,
                            onClock: (h, o) {
                              if (h != hour || offset != o) {
                                setState(() {
                                  hour = h;
                                  offset = o;
                                });
                              }
                            },
                            onLocation: (name) => setState(() {
                              if (!talking && nearby?.place.name != name) {
                                nearby = TownStop.parse(name);
                                if (destination != null &&
                                    nearby == destination?.place) {
                                  nearby = destination;
                                  destination = null;
                                }
                              }
                            }),
                            talking: talking,
                            served: served,
                          ),
                        if (scene == SceneState.loading)
                          const Center(child: CircularProgressIndicator()),
                        if (missing)
                          Center(
                            child: SingleChildScrollView(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.ramen_dining_rounded,
                                    size: 54,
                                    color: theme.colorScheme.primary,
                                  ),
                                  if (!talking)
                                    DropdownButton<TownStop>(
                                      isExpanded: true,
                                      value: nearby,
                                      hint: const Text('Chọn địa điểm'),
                                      items: [
                                        for (final place
                                            in TownStop.values.where(
                                              (s) =>
                                                  festival ||
                                                  s != TownStop.festival,
                                            ))
                                          DropdownMenuItem(
                                            value: place,
                                            child: Text(
                                              '${place.title} · ${place.host}',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (value) =>
                                          setState(() => nearby = value),
                                    ),
                                  const Text(
                                    'Cảnh 3D chưa sẵn sàng. Vẫn có thể luyện câu.',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!talking) ...[
                          Positioned(
                            top: 10,
                            left: 10,
                            child: Material(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(24),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  BackButton(onPressed: close),
                                  Text(
                                    nearby?.title ?? 'Harumachi',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(width: 18),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 64,
                            left: 10,
                            child: Material(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(22),
                              child: TextButton.icon(
                                icon: const Icon(
                                  Icons.auto_stories_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  journal.hasError
                                      ? 'Tải lại sổ'
                                      : 'Sổ phố · ${journal.valueOrNull?.contacts ?? 0}/12',
                                ),
                                onPressed:
                                    scene == SceneState.loading ||
                                        journal.isLoading
                                    ? null
                                    : () {
                                        if (journal.hasError) {
                                          ref.invalidate(worldJournalProvider);
                                          return;
                                        }
                                        showJournal(journal.requireValue);
                                      },
                              ),
                            ),
                          ),
                          if (nearby != null)
                            Positioned(
                              right: 14,
                              bottom: 28,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: box.maxWidth * .54,
                                  maxHeight: box.maxHeight - 102 > 48
                                      ? box.maxHeight - 102
                                      : 48,
                                ),
                                child: SingleChildScrollView(
                                  reverse: true,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (activity != null &&
                                          activity != stop) ...[
                                        ActionChip(
                                          avatar: const Icon(
                                            Icons.schedule,
                                            size: 18,
                                          ),
                                          label: Text(activity.action),
                                          onPressed: () => open(activity),
                                        ),
                                        const SizedBox(height: 6),
                                      ],
                                      if (stop.place == TownStop.plaza &&
                                          festival) ...[
                                        ActionChip(
                                          label: const Text('Lễ hội hoa'),
                                          onPressed: () =>
                                              open(TownStop.festival),
                                        ),
                                        const SizedBox(height: 6),
                                      ],
                                      if (stop.guest != null) ...[
                                        ActionChip(
                                          avatar: const Icon(
                                            Icons.people_outline,
                                            size: 18,
                                          ),
                                          label: Text(
                                            'Gặp ${(stop != stop.place.guest ? stop.guest! : stop.place).host}',
                                          ),
                                          onPressed: () => open(
                                            stop != stop.place.guest
                                                ? stop.guest
                                                : stop.place,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                      ],
                                      FilledButton.icon(
                                        onPressed: () => open(),
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          checkpoint?.stage ==
                                                  TutorStage.complete
                                              ? (stop == TownStop.ramen
                                                    ? 'Ghé lại quán'
                                                    : 'Luyện lại')
                                              : '${stop.action} · ${stop.unit.pattern}',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (talking)
                    Container(
                      constraints: BoxConstraints(
                        maxHeight: box.maxHeight * .76,
                      ),
                      color: theme.colorScheme.surface,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                        child: conversation(context),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
