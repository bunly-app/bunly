import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/ai_coach.dart';
import '../../grammar/domain/grammar_point.dart';
import '../../grammar/presentation/listen_button.dart';
import '../../settings/domain/japanese_packs.dart';
import '../domain/dialogue.dart';
import '../domain/tutor.dart';
import '../domain/tutor_units.dart';
import 'ink_pad.dart';
import 'japanese_draft.dart';
import '../../world/presentation/world_screen.dart';
import '../../world/domain/town_stop.dart';
import 'tutor_art.dart';
import 'frog_coach.dart';

export 'tutor_art.dart' show TutorArt;

class TutorIntro extends ConsumerStatefulWidget {
  const TutorIntro({
    super.key,
    required this.unit,
    this.returnToJourney = false,
  });
  final TutorUnit unit;
  final bool returnToJourney;
  @override
  ConsumerState<TutorIntro> createState() => _TutorIntroState();
}

class _TutorIntroState extends ConsumerState<TutorIntro> {
  bool wish = true;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = widget.unit;
    final stage = ref.watch(tutorProgressProvider).valueOrNull?[unit.id]?.stage;
    final link = TownStop.forLesson(unit.id, stage);
    final world =
        link == TownStop.festival &&
            !TownStop.festivalOpen(
              ref.watch(tutorProgressProvider).valueOrNull ?? {},
            )
        ? null
        : link;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${unit.level}   /   Gia sư', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(
          unit.pattern,
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(unit.meaning, style: theme.textTheme.titleMedium),
        const SizedBox(height: 14),
        TutorArt(place: unit.prompts.first.place),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => setState(() => wish = !wish),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (unit.stem.isNotEmpty)
                Text(unit.stem, style: theme.textTheme.headlineMedium),
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: Text(
                  wish ? unit.to : unit.from,
                  key: ValueKey(wish),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Icon(Icons.swap_horiz_rounded),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            wish ? unit.rule : 'Chạm để xem cách dùng mẫu này',
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(unit.sample, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(width: 8),
            ListenButton(unit.sample),
          ],
        ),
        const SizedBox(height: 6),
        Text(unit.translation),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const ValueKey('tutor-start'),
          onPressed: () async {
            final completed = await Navigator.push(
              context,
              MaterialPageRoute<bool>(
                builder: (_) => TutorScreen(
                  id: unit.id,
                  replay: stage == TutorStage.complete,
                ),
              ),
            );
            if (completed == true &&
                context.mounted &&
                widget.returnToJourney) {
              Navigator.pop(context);
            }
          },
          icon: const Icon(Icons.arrow_forward),
          iconAlignment: IconAlignment.end,
          label: Text(
            stage == TutorStage.complete
                ? 'Luyện lại'
                : stage == null
                ? 'Thử đặt câu'
                : 'Học tiếp',
          ),
        ),
        if (world != null && ref.watch(worldVisitProvider) != null)
          TextButton.icon(
            icon: const Icon(Icons.public),
            label: Text('${world.action} ở World'),
            onPressed: () async {
              final next = await Navigator.of(context).push(
                MaterialPageRoute<String>(
                  builder: (_) => WorldScreen(start: world),
                ),
              );
              if (next != null && context.mounted) {
                await Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) => TutorScreen(id: next),
                  ),
                );
              }
            },
          ),
      ],
    );
  }
}

class TutorScreen extends ConsumerStatefulWidget {
  const TutorScreen({super.key, this.id = taiId, this.replay = false});
  final bool replay;
  final String id;
  @override
  ConsumerState<TutorScreen> createState() => _TutorScreenState();
}

class _TutorScreenState extends ConsumerState<TutorScreen>
    with WidgetsBindingObserver {
  static const _uuid = Uuid();
  TutorUnit get unit => tutorById[widget.id]!;
  final inputFocus = FocusNode();
  final field = TextEditingController();
  final ink = InkDraft();
  final padKey = GlobalKey();
  late final voice = ref.read(speakTurnProvider);
  bool voiceUsed = false;
  bool _usedVoiceForDraft = false;
  bool checkingAccess = false;
  bool checkingAi = false;
  WritingFeedbackResult? _aiFeedback;
  int visibility = 0;
  int generation = 0;
  bool explained = false,
      decoding = false,
      listening = false,
      writing = false,
      busy = false,
      assisted = false,
      repeat = false;
  TutorStage? current;
  String? _message;
  CoachTone tone = CoachTone.hint;
  String? get message => _message;
  set message(String? value) {
    _message = value;
    tone = CoachTone.hint;
  }

  @override
  void initState() {
    super.initState();
    if (widget.replay) {
      repeat = true;
      current = TutorStage.weekend;
    }
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      visibility++;
      if (listening) cancel();
    }
  }

  void cancel() {
    generation++;
    if (listening) unawaited(voice.cancel());
    setState(() {
      listening = false;
      checkingAccess = false;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    if (listening) unawaited(voice.cancel());
    if (voiceUsed) unawaited(voice.release());
    inputFocus.dispose();
    field.dispose();
    super.dispose();
  }

  GrammarPoint _asGrammarPoint() => GrammarPoint(
    id: unit.id,
    pattern: unit.pattern,
    level: unit.level,
    category: 'tutor',
    meaning: unit.meaning,
    formula: unit.rule,
    usage: unit.translation,
    examples: [GrammarExample(unit.sample, unit.translation)],
  );

  void insert(String words, {bool fromInk = false, bool fromVoice = false}) {
    final sel = field.selection;
    final start = sel.isValid ? sel.start : field.text.length;
    final end = sel.isValid ? sel.end : start;
    field.value = TextEditingValue(
      text: field.text.replaceRange(start, end, words),
      selection: TextSelection.collapsed(offset: start + words.length),
    );
    setState(() {
      writing = fromInk;
      _usedVoiceForDraft = fromVoice;
      _aiFeedback = null;
      message = fromInk ? null : 'Kiểm tra câu trước khi gửi.';
    });
  }

  Future<void> listen() async {
    if (checkingAccess || listening || busy) return;
    FocusScope.of(context).unfocus();
    if (!explained) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Nói một câu tiếng Nhật'),
          content: const Text(
            'Bunly cần quyền mic để nghe tối đa 10 giây. Âm thanh chỉ xử lý trên máy. Bạn có thể dừng, sửa chữ rồi mới gửi. Nếu vừa cấp quyền, hãy chạm Nói lần nữa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tiếp tục'),
            ),
          ],
        ),
      );
      if (!mounted ||
          proceed != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      explained = true;
    }
    final id = ++generation;
    final epoch = visibility;
    setState(() {
      checkingAccess = true;
      message = null;
    });
    final access = await voice.checkAccess().timeout(
      const Duration(seconds: 45),
      onTimeout: () => MicrophoneAccess.unavailable,
    );
    if (!mounted || id != generation) return;
    setState(() => checkingAccess = false);
    if (access != MicrophoneAccess.ready ||
        visibility != epoch ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      setState(
        () => message = switch (access) {
          MicrophoneAccess.denied =>
            'Bunly chưa có quyền mic. Bạn có thể gõ hoặc viết tiếp.',
          MicrophoneAccess.unavailable =>
            'Chưa kiểm tra được quyền mic. Bạn có thể gõ hoặc viết.',
          MicrophoneAccess.granted =>
            'Đã cấp quyền. Chạm Nói lần nữa để bắt đầu.',
          MicrophoneAccess.ready => 'Chạm Nói khi bạn sẵn sàng.',
        },
      );
      return;
    }
    voiceUsed = true;
    decoding = false;
    final before = field.value;
    setState(() {
      listening = true;
      writing = false;
      message = null;
    });
    final raw = await voice(false).timeout(
      const Duration(seconds: 45),
      onTimeout: () {
        if (mounted && id == generation) unawaited(voice.cancel());
        return null;
      },
    );
    if (!mounted || id != generation) return;
    setState(() => listening = false);
    if (before != field.value) return;
    final words = raw?.replaceAll(RegExp(r'[\s　]'), '') ?? '';
    if (words.isEmpty) {
      setState(
        () => message = 'Chưa nghe rõ. Hãy thử câu ngắn hơn hoặc gõ tiếp.',
      );
      return;
    }
    insert(words, fromVoice: true);
  }

  // Commit help before revealing it. Closing the route cannot reset a hint.
  Future<void> help(
    TutorStage stage,
    String hint, {
    bool correction = false,
  }) async {
    if (busy || listening || checkingAccess) return;
    setState(() => busy = true);
    try {
      if (!repeat && !assisted) {
        await ref.read(tutorLessonProvider)!.markHelp(widget.id, stage);
        if (!mounted) return;
        ref.invalidate(tutorProgressProvider);
      }
      setState(() {
        current = stage;
        assisted = true;
        _aiFeedback = null;
        message = hint;
        if (correction) tone = CoachTone.retry;
      });
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Chưa lưu được lượt gợi ý. Hãy thử lại.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit(TutorStage stage) async {
    if (busy || listening || checkingAccess || field.text.trim().isEmpty) {
      return;
    }
    final lesson = ref.read(tutorLessonProvider)!;
    final learnerText = field.text.trim();
    final result = unit.check(stage, field.text);
    final evaluator = ref.read(evaluateLearnerSentenceProvider);

    if (result != TutorResult.correct && evaluator != null) {
      final submitGen = ++generation;
      final prompt = unit.prompt(stage);
      FocusScope.of(context).unfocus();
      setState(() {
        busy = true;
        checkingAi = true;
        _aiFeedback = null;
        message = 'Cốm đang đọc và chấm câu của bạn…';
        tone = CoachTone.hint;
      });
      try {
        final feedback = await evaluator(
          requestId: _uuid.v4(),
          point: _asGrammarPoint(),
          promptVi: '${prompt.place}: ${prompt.question}',
          learnerSentence: learnerText,
          referenceJa: prompt.example,
          isVoice: _usedVoiceForDraft,
        );
        if (!mounted || submitGen != generation) return;
        if (feedback.meaningOk && feedback.grammarOk) {
          final next = repeat
              ? (assisted || stage == TutorStage.weekend
                    ? stage.afterHelp
                    : TutorStage.complete)
              : await lesson.advance(stage, id: widget.id, assisted: assisted);
          if (!mounted || submitGen != generation) return;
          ref.invalidate(tutorProgressProvider);
          setState(() {
            current = next;
            _aiFeedback = feedback;
            message = assisted
                ? 'Bạn đã sửa đúng. Thử một tình huống mới nhé.'
                : 'Đúng rồi! Thử dùng ${unit.pattern} ở tình huống khác.';
            tone = CoachTone.correct;
            assisted = false;
            writing = false;
            _usedVoiceForDraft = false;
            ink.clear();
            field.clear();
            busy = false;
            checkingAi = false;
          });
          return;
        }
        setState(() {
          _aiFeedback = feedback;
          message = 'Cùng sửa một chút nhé!';
          tone = CoachTone.retry;
          busy = false;
          checkingAi = false;
        });
        return;
      } catch (_) {
        if (!mounted || submitGen != generation) return;
        setState(() {
          busy = false;
          checkingAi = false;
          _aiFeedback = null;
        });
        // Fall through cleanly to local rule-based feedback when offline/unavailable.
      }
    }

    if (result == TutorResult.ending) {
      await help(
        stage,
        unit.id == taiId
            ? 'Bỏ ます trước khi thêm たい. Ví dụ, 見ます → 見たいです。'
            : unit.rule,
        correction: true,
      );
      return;
    }
    if (result != TutorResult.correct) {
      setState(() {
        _aiFeedback = null;
        message = result == TutorResult.different
            ? 'Đúng mẫu ${unit.pattern}. Hãy thử trả lời đúng tình huống trên.'
            : result.message;
        if (result != TutorResult.unknown && result != TutorResult.clarify) {
          tone = CoachTone.retry;
        }
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      final next = repeat
          ? (assisted || stage == TutorStage.weekend
                ? stage.afterHelp
                : TutorStage.complete)
          : await lesson.advance(stage, id: widget.id, assisted: assisted);
      if (!mounted) return;
      ref.invalidate(tutorProgressProvider);
      setState(() {
        current = next;
        _aiFeedback = null;
        message = assisted
            ? 'Bạn đã sửa đúng. Thử một tình huống mới nhé.'
            : 'Đúng rồi! Thử dùng ${unit.pattern} ở tình huống khác.';
        tone = CoachTone.correct;
        assisted = false;
        writing = false;
        _usedVoiceForDraft = false;
        ink.clear();
        field.clear();
      });
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Chưa lưu được tiến độ. Hãy gửi lại.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(tutorProgressProvider);
    final checkpoint = saved.valueOrNull?[widget.id];
    final stage = current ?? checkpoint?.stage ?? TutorStage.weekend;
    final prompt = stage == TutorStage.complete ? null : unit.prompt(stage);
    final guided =
        assisted ||
        (!repeat && current == null && checkpoint?.assisted == true);
    final mic = ref.watch(tutorVoiceProvider);
    final speechPack = ref.watch(
      japanesePacksControllerProvider.select((s) => s.speech),
    );
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text('Đặt câu với ${unit.pattern}'),
        actions: [
          if (mic.valueOrNull == true &&
              widget.id == taiId &&
              ref.watch(samplePackProvider))
            IconButton(
              tooltip: 'Thử giọng mẫu',
              icon: const Icon(Icons.graphic_eq),
              onPressed: listening || busy || checkingAccess
                  ? null
                  : () async {
                      inputFocus.unfocus();
                      final timer = Stopwatch()..start();
                      voiceUsed = true;
                      final result = voice.sample().whenComplete(timer.stop);
                      await showModalBottomSheet<void>(
                        context: context,
                        useSafeArea: true,
                        showDragHandle: true,
                        builder: (ctx) => SafeArea(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Nhận giọng trên máy',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Dùng âm thanh có sẵn. Mic vẫn tắt.',
                                ),
                                const SizedBox(height: 20),
                                const Text('Câu gốc'),
                                const SizedBox(height: 4),
                                Text(
                                  unit.sample,
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 16),
                                FutureBuilder<String?>(
                                  future: result,
                                  builder: (_, snapshot) {
                                    if (snapshot.connectionState !=
                                        ConnectionState.done) {
                                      return const LinearProgressIndicator();
                                    }
                                    final heard = snapshot.data;
                                    if (heard == null) {
                                      return const Text(
                                        'Không đọc được mẫu. Bạn vẫn có thể gõ hoặc viết.',
                                      );
                                    }
                                    final exact =
                                        normalizeTutor(unit.sample) ==
                                        normalizeTutor(heard);
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Vosk nhận được · ${timer.elapsedMilliseconds} ms',
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          heard,
                                          style: theme.textTheme.titleLarge,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          exact
                                              ? 'Khớp câu mẫu'
                                              : 'Có khác biệt với câu mẫu',
                                          style: theme.textTheme.labelLarge,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Quay lại bài'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (timer.isRunning) await voice.cancel();
                    },
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: current == null && saved.hasError
                ? TextButton(
                    onPressed: () => ref.invalidate(tutorProgressProvider),
                    child: const Text('Thử đọc lại tiến độ'),
                  )
                : current == null && saved.isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    children: [
                      if (stage == TutorStage.complete) ...[
                        const SizedBox(height: 32),
                        FrogCoach(
                          repeat
                              ? 'Bạn đã luyện lại trọn bài rồi!'
                              : 'Xong bài rồi! Đập tay nào!',
                          tone: CoachTone.finish,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Bạn đã tự đặt câu với ${unit.pattern}.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Xong'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => setState(() {
                            repeat = true;
                            current = TutorStage.weekend;
                            message = null;
                          }),
                          child: const Text('Luyện lại'),
                        ),
                      ] else ...[
                        Text(
                          '${stage == TutorStage.weekend || guided ? 'Luyện tập' : 'Tự đặt câu'}   /   ${prompt!.place}',
                          style: theme.textTheme.labelLarge,
                        ),
                        if (!writing && !keyboard) ...[
                          const SizedBox(height: 12),
                          TutorArt(place: prompt.place),
                        ],
                        const SizedBox(height: 14),
                        if (message == null && !writing && !keyboard)
                          FrogCoach(prompt.question)
                        else
                          Text(
                            prompt.question,
                            style: theme.textTheme.titleLarge,
                          ),
                        if (stage == TutorStage.weekend &&
                            widget.id == taiId) ...[
                          const SizedBox(height: 6),
                          const Text('週末、何をしたいですか。'),
                        ],
                        const SizedBox(height: 14),
                        JapaneseDraft(
                          inputKey: const ValueKey('tutor-draft'),
                          controller: field,
                          focusNode: inputFocus,
                          readOnly: busy || listening || writing,
                          onChanged: (_) => setState(() {
                            message = null;
                            _aiFeedback = null;
                            _usedVoiceForDraft = false;
                          }),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.spaceEvenly,
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            TextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () {
                                      cancel();
                                      setState(() => writing = false);
                                      inputFocus.requestFocus();
                                    },
                              icon: const Icon(Icons.keyboard),
                              label: const Text('Gõ'),
                            ),
                            TextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () {
                                      cancel();
                                      FocusScope.of(context).unfocus();
                                      setState(() {
                                        writing = true;
                                        message = null;
                                      });
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            final target =
                                                padKey.currentContext;
                                            if (mounted &&
                                                writing &&
                                                target != null) {
                                              Scrollable.ensureVisible(
                                                target,
                                                alignmentPolicy:
                                                    ScrollPositionAlignmentPolicy
                                                        .keepVisibleAtEnd,
                                              );
                                            }
                                          });
                                    },
                              icon: const Icon(Icons.gesture),
                              label: const Text('Viết'),
                            ),
                            TextButton.icon(
                              onPressed: busy || checkingAccess
                                  ? null
                                  : listening
                                  ? cancel
                                  : mic.valueOrNull == true
                                  ? listen
                                  : () {
                                      if (speechPack.isWorking) {
                                        final pct = speechPack.progress != null
                                            ? ' (${(speechPack.progress!.clamp(0.0, 1.0) * 100).round()}%)'
                                            : '';
                                        setState(
                                          () => message =
                                              'Đang tự động cài gói nhận giọng tiếng Nhật trên máy$pct… Bạn có thể gõ hoặc viết trong lúc chờ.',
                                        );
                                      } else if (speechPack.canRetry) {
                                        unawaited(
                                          ref
                                              .read(
                                                japanesePacksControllerProvider
                                                    .notifier,
                                              )
                                              .retryPack(
                                                JapanesePackKind.speech,
                                              ),
                                        );
                                        setState(
                                          () => message =
                                              'Đang thử tải lại gói nhận giọng tiếng Nhật trên máy…',
                                        );
                                      } else {
                                        setState(
                                          () => message =
                                              'Chưa có gói nhận giọng Nhật trên máy. Bạn có thể gõ hoặc viết.',
                                        );
                                      }
                                    },
                              icon: Icon(
                                listening ? Icons.stop_circle : Icons.mic_none,
                              ),
                              label: Text(listening ? 'Hủy nghe' : 'Nói'),
                            ),
                          ],
                        ),
                        if (listening) ...[
                          const SizedBox(height: 10),
                          const LinearProgressIndicator(),
                          const SizedBox(height: 8),
                          if (!decoding)
                            TextButton.icon(
                              onPressed: () {
                                setState(() => decoding = true);
                                unawaited(voice.stop());
                              },
                              icon: const Icon(Icons.done),
                              label: const Text('Nói xong'),
                            )
                          else
                            const Text(
                              'Đang chuyển giọng nói thành chữ trên máy…',
                            ),
                        ],
                        if (writing) ...[
                          const SizedBox(height: 10),
                          InkPad(
                            key: padKey,
                            draft: ink,
                            controller: field,
                            onText: (words) => insert(words, fromInk: true),
                            onDone: () => setState(() {
                              writing = false;
                              message = ink.strokes.isEmpty
                                  ? null
                                  : 'Nét chưa chọn vẫn còn ở mục Viết.';
                            }),
                          ),
                        ],
                        if (message != null) ...[
                          const SizedBox(height: 10),
                          FrogCoach(
                            tone == CoachTone.retry
                                ? 'Cùng sửa một chút nhé!'
                                : message!,
                            tone: tone,
                            detail:
                                tone == CoachTone.retry && _aiFeedback == null
                                ? message
                                : null,
                          ),
                        ],
                        if (_aiFeedback case final ai?) ...[
                          const SizedBox(height: 10),
                          _TutorAiFeedbackCard(
                            key: const ValueKey('tutor-ai-feedback'),
                            feedback: ai,
                            isVoice: _usedVoiceForDraft || voiceUsed,
                          ),
                        ],
                        if (!writing) ...[
                          const SizedBox(height: 12),
                          FilledButton(
                            key: const ValueKey('tutor-submit'),
                            onPressed:
                                busy ||
                                    checkingAccess ||
                                    listening ||
                                    writing ||
                                    field.text.trim().isEmpty
                                ? null
                                : () => submit(stage),
                            child: Text(
                              checkingAi
                                  ? 'Cốm đang chấm…'
                                  : busy
                                  ? 'Đang lưu…'
                                  : 'Trả lời',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: busy || checkingAccess || listening
                                ? null
                                : () => help(stage, 'Ví dụ: ${prompt.example}'),
                            child: const Text('Xem câu mẫu'),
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

class _TutorAiFeedbackCard extends StatelessWidget {
  const _TutorAiFeedbackCard({
    super.key,
    required this.feedback,
    this.isVoice = false,
  });

  final WritingFeedbackResult feedback;
  final bool isVoice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final type = Theme.of(context).textTheme;

    Widget pill(String label, bool positive) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: positive ? tones.primaryFixed : colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: type.labelSmall?.copyWith(
          color: positive ? tones.onPrimaryFixed : colors.onTertiaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tones.subtleBorder.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              pill(
                feedback.meaningOk ? 'Ý nghĩa: Đạt' : 'Ý nghĩa: Cần chỉnh',
                feedback.meaningOk,
              ),
              pill(
                feedback.grammarOk
                    ? 'Ngữ pháp: Đúng mẫu'
                    : 'Ngữ pháp: Chưa khớp',
                feedback.grammarOk,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Độ tự nhiên: ${feedback.naturalnessLabel}',
                  style: type.labelSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(
            feedback.feedbackVi,
            style: type.bodyMedium?.copyWith(height: 1.5),
          ),
          if (feedback.issuesVi.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final issue in feedback.issuesVi)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: colors.primary)),
                    Expanded(
                      child: SelectableText(
                        issue,
                        style: type.bodyMedium?.copyWith(height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (feedback.improvedSentenceJa.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tones.primaryFixed.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Câu gợi ý tự nhiên hơn',
                    style: type.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    feedback.improvedSentenceJa,
                    style: type.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (feedback.improvedNoteVi.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      feedback.improvedNoteVi,
                      style: type.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (isVoice) ...[
            const SizedBox(height: 8),
            Text(
              'AI chỉ góp ý câu chữ từ bản nhận giọng nói, không chấm phát âm.',
              style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
