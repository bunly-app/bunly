import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/ai_coach.dart';
import '../../grammar/domain/grammar_point.dart';
import '../domain/scene_session.dart';
import 'intent_sheet.dart';
import 'frog_coach.dart';
import 'dialogue_screen.dart';
import '../../grammar/presentation/listen_button.dart';

class SceneScreen extends ConsumerStatefulWidget {
  const SceneScreen({super.key, this.resume, this.review});
  final Widget? review;
  final LessonCheckpoint? resume;
  @override
  ConsumerState<SceneScreen> createState() => _SceneState();
}

class _SceneState extends ConsumerState<SceneScreen> {
  final field = TextEditingController();
  final inputFocus = FocusNode();
  final scroll = ScrollController();
  bool typing = false;
  int? selectedSample;
  bool composingWithTiles = false, showSample = false;
  final parts = <String>[];
  static const words = ['使って', 'ください', 'フラッシュ', 'もいいですか', 'を'];
  static const _permissionPoint = GrammarPoint(
    id: '10000000-0000-0000-0000-000000000004',
    pattern: '〜てもいい',
    level: 'N5',
    category: 'permission',
    meaning: 'Được phép làm việc gì',
    formula: 'Động từ thể て + もいいですか',
    usage: 'Hỏi xin phép lịch sự.',
    examples: [
      GrammarExample('ここで写真を撮ってもいいですか。', 'Tôi có thể chụp ảnh ở đây không?'),
    ],
  );

  bool _checkingAi = false;
  WritingFeedbackResult? _aiFeedback;
  int _aiGeneration = 0;

  void updateParts(void Function() change) {
    setState(() {
      change();
      issue = null;
      _aiFeedback = null;
      error = null;
    });
  }

  void top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  late LessonCheckpoint? checkpoint = widget.resume;
  SceneTurn turn = SceneTurn.photo;
  bool retried = false,
      repaired = false,
      hint = false,
      busy = false,
      done = false,
      received = false;
  SceneIssue? issue;
  String? code, error;
  Timer? timer;
  DateTime? deadline;
  SceneBridge? bridge;
  @override
  void dispose() {
    timer?.cancel();
    scroll.dispose();
    field.dispose();
    inputFocus.dispose();
    super.dispose();
  }

  Future<void> save(LessonCheckpoint? value) async {
    await ref.read(sceneStoreProvider)?.save(value);
    if (mounted) ref.invalidate(checkpointProvider);
  }

  Widget comparePhoto() => TextButton.icon(
    onPressed: busy ? null : () => showIntentSheet(context, selectedSample!),
    icon: const Icon(Icons.compare_arrows_rounded),
    label: const Text('Ai sẽ chụp ảnh?'),
  );

  // Persist only learning flags, never the draft or selected words.
  Future<bool> rememberFlash({bool help = false, bool retry = false}) async {
    final current = checkpoint!;
    if ((!help || current.flashHelp) && (!retry || current.flashRetry)) {
      return true;
    }
    final next = current.rememberFlash(help: help, retry: retry);
    setState(() => busy = true);
    try {
      await save(next);
      checkpoint = next;
      return mounted;
    } catch (_) {
      if (mounted) setState(() => error = 'Chưa lưu được. Hãy thử lại.');
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> useHelp({bool tiles = false}) async {
    if (busy) return;
    if (turn == SceneTurn.flash && !await rememberFlash(help: true)) return;
    if (!mounted) return;
    if (tiles) {
      inputFocus.unfocus();
      top();
    }
    setState(() {
      hint = true;
      error = null;
      if (tiles) {
        composingWithTiles = true;
        issue = null;
      } else {
        showSample = true;
      }
    });
  }

  void _insertToken(String token) {
    if (busy) return;
    final selection = field.selection;
    final start = selection.isValid ? selection.start : field.text.length;
    final end = selection.isValid ? selection.end : field.text.length;
    field.value = TextEditingValue(
      text: field.text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() {
      issue = null;
      _aiFeedback = null;
      error = null;
    });
  }

  Future<void> submit(String answer, {int? sample}) async {
    if (busy ||
        done ||
        received ||
        (turn == SceneTurn.photo && checkpoint != null)) {
      return;
    }
    var effectiveAnswer = answer;
    if (!composingWithTiles &&
        (typing || turn == SceneTurn.flash) &&
        field.value.composing.isValid &&
        !field.value.composing.isCollapsed) {
      field.value = field.value.copyWith(composing: TextRange.empty);
      effectiveAnswer = field.text;
    }
    if (effectiveAnswer.trim().isEmpty) {
      setState(() => error = 'Hãy nhập câu tiếng Nhật trước khi gửi.');
      inputFocus.requestFocus();
      return;
    }
    top();
    FocusScope.of(context).unfocus();
    var verdict = turn.judge(effectiveAnswer);
    WritingFeedbackResult? aiResult;
    final evaluator = ref.read(evaluateLearnerSentenceProvider);

    if (sample == null &&
        verdict != SceneIssue.none &&
        verdict != SceneIssue.actor &&
        evaluator != null) {
      final gen = ++_aiGeneration;
      setState(() {
        busy = true;
        _checkingAi = true;
        _aiFeedback = null;
        error = null;
      });
      try {
        final feedback = await evaluator(
          requestId: const Uuid().v4(),
          point: _permissionPoint,
          promptVi: turn == SceneTurn.photo
              ? 'Bạn đang ở bảo tàng. Hãy hỏi nhân viên xem bạn có được phép chụp bức tranh không.'
              : 'Bạn đang ở bảo tàng. Hãy hỏi nhân viên xem bạn có được phép dùng đèn flash không.',
          learnerSentence: effectiveAnswer.trim(),
          referenceJa: turn.sample,
        );
        if (!mounted || gen != _aiGeneration) return;
        aiResult = feedback;
        if (feedback.meaningOk && feedback.grammarOk) {
          verdict = SceneIssue.none;
        }
      } catch (_) {
        if (!mounted || gen != _aiGeneration) return;
        aiResult = null;
      } finally {
        if (mounted && gen == _aiGeneration) {
          setState(() {
            busy = false;
            _checkingAi = false;
          });
        }
      }
    }

    if (verdict != SceneIssue.none &&
        turn == SceneTurn.flash &&
        !await rememberFlash(retry: true)) {
      return;
    }
    if (!mounted) return;
    setState(() {
      selectedSample = sample;
      issue = verdict;
      _aiFeedback = aiResult;
      error = null;
    });
    if (verdict != SceneIssue.none) {
      if (turn == SceneTurn.photo) {
        repaired = true;
      } else {
        retried = true;
      }
      return;
    }
    setState(() => busy = true);
    try {
      final point = turn == SceneTurn.photo
          ? LessonCheckpoint(
              const Uuid().v4().replaceAll('-', ''),
              repaired: repaired,
              hintUsed: hint,
            )
          : null;
      await save(point);
      if (mounted) {
        setState(() {
          if (point != null) checkpoint = point;
          done = point == null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Chưa lưu được. Thử gửi lại.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> publish() async {
    if (busy || code != null || received || checkpoint == null) return;
    bridge = ref.read(sceneBridgeProvider);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final issued = await bridge!.publish(checkpoint!);
      if (!mounted) return;
      setState(() => code = issued);
      deadline = DateTime.now().add(const Duration(seconds: 125));
      timer = Timer.periodic(const Duration(seconds: 2), (_) => check(issued));
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Chưa kết nối được Web qua USB. Thử lại hoặc học trên máy này.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool checking = false;
  Future<void> check(String issued) async {
    if (checking || busy) return;
    checking = true;
    try {
      final status = await bridge!.status(issued);
      if (!mounted || code != issued || busy) return;
      if (status == 'received') {
        await save(null);
        if (!mounted) return;
        timer?.cancel();
        setState(() {
          received = true;
          code = null;
          error = null;
        });
      } else if (status == 'expired') {
        timer?.cancel();
        setState(() {
          code = null;
          error = 'Mã hết hạn. Hãy lấy mã mới.';
        });
      } else if (error != null) {
        setState(() => error = null);
      }
    } catch (_) {
      if (mounted && code == issued) {
        if (DateTime.now().isAfter(deadline!)) {
          timer?.cancel();
          setState(() {
            code = null;
            error = 'Mã đã hết hạn. Kiểm tra Web trước khi học tiếp.';
          });
        } else {
          setState(() => error = 'Chưa xác nhận được. Kiểm tra cáp USB.');
        }
      }
    } finally {
      checking = false;
    }
  }

  Future<void> stay() async {
    if (busy || checking || received || turn != SceneTurn.photo) return;
    setState(() => busy = true);
    if (code != null) {
      try {
        await bridge!.cancel(code!);
      } catch (_) {
        if (mounted) {
          setState(() {
            busy = false;
            error = 'Kiểm tra Web và cáp trước khi chuyển lại.';
          });
        }
        return;
      }
    }
    timer?.cancel();
    if (mounted) {
      setState(() {
        busy = false;
        code = null;
        turn = SceneTurn.flash;
        typing = false;
        top();
        issue = null;
        _aiFeedback = null;
        hint = checkpoint!.flashHelp;
        retried = checkpoint!.flashRetry;
        showSample = false;
        error = null;
        field.clear();
      });
    }
  }

  Widget japanese(String s) => Text(
    s,
    locale: const Locale('ja'),
    style: const TextStyle(
      fontSize: 22,
      height: 1.5,
      fontWeight: FontWeight.w600,
    ),
  );
  Widget reply(
    String sentence,
    String translation, {
    IconData icon = Icons.support_agent_rounded,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nhân viên',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: colors.primary),
                  ),
                ),
                ListenButton(sentence),
              ],
            ),
            const SizedBox(height: 8),
            japanese(sentence),
            const SizedBox(height: 6),
            Text(translation, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget action(String title, VoidCallback callback, {IconData? icon}) =>
      FilledButton(
        onPressed: busy ? null : callback,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy) ...[
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
            ] else if (icon != null) ...[
              Icon(icon, size: 21),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(title, textAlign: TextAlign.center)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final photo = turn == SceneTurn.photo;
    final ready = photo && checkpoint != null;
    final colors = Theme.of(context).colorScheme;
    final wrong = issue != null && issue != SceneIssue.none;
    final transfer = ref.watch(sceneBridgeProvider) != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final input = !photo || typing;
    final tiles = !photo && composingWithTiles;
    final fix = wrong && issue == SceneIssue.actor;
    final hasAiCoach = ref.watch(evaluateLearnerSentenceProvider) != null;
    return PopScope(
      canPop: !busy && code == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && code != null) {
          setState(
            () => error =
                'Nhập mã trên Web hoặc chọn tiếp tục trên điện thoại để hủy mã.',
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Bảo tàng · ${photo ? 1 : 2}/2'),
          actions: [
            if (!busy && code == null)
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const DialogueScreen(),
                  ),
                ),
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: const Text('Đối đáp'),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                controller: scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.manual,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                children: [
                  LinearProgressIndicator(
                    value: photo ? 0.5 : 1,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 20),
                  AnimatedSwitcher(
                    duration: duration,
                    child: Align(
                      key: ValueKey((turn, ready, received, done)),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        received
                            ? 'Web đã nhận bài'
                            : done
                            ? 'Bạn đã hỏi đúng'
                            : ready
                            ? 'Bạn đã xin phép đúng'
                            : photo
                            ? 'Xin phép tự chụp ảnh'
                            : 'Xin phép bật flash',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (received || done) ...[
                    if (received) ...[
                      Icon(
                        Icons.devices_rounded,
                        size: 54,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Hãy tiếp tục câu hỏi về đèn flash trên máy tính.',
                        textAlign: TextAlign.center,
                      ),
                    ] else ...[
                      const FrogCoach(
                        'Bạn xin phép đúng rồi! Chỉ có đèn flash là không được dùng thôi.',
                        tone: CoachTone.finish,
                      ),
                      const SizedBox(height: 10),
                      reply(
                        'すみません、フラッシュは使えません。',
                        'Xin lỗi, ở đây không được dùng đèn flash.',
                        icon: Icons.flash_off_rounded,
                      ),
                      if (_aiFeedback case final ai?) ...[
                        const SizedBox(height: 12),
                        _SceneAiFeedbackCard(
                          key: const ValueKey('scene-ai-feedback'),
                          feedback: ai,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(checkpoint!.summary(hint: hint, retried: retried)),
                      if (checkpoint!.repaired || retried) ...[
                        const SizedBox(height: 8),
                        const Text(
                          '〜てください nhờ người khác làm. 〜てもいいですか xin phép tự làm.',
                        ),
                      ],
                    ],
                    const SizedBox(height: 24),
                    if (widget.review != null)
                      FilledButton(
                        onPressed: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => widget.review!,
                          ),
                        ),
                        child: const Text('Ôn 〜てもいい'),
                      ),
                    const SizedBox(height: 8),
                    if (widget.review != null)
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Xong'),
                      )
                    else
                      action('Xong', () => Navigator.pop(context)),
                  ] else if (ready) ...[
                    const FrogCoach(
                      'Đúng rồi! Mình thử hỏi thêm một câu nhé.',
                      tone: CoachTone.correct,
                    ),
                    const SizedBox(height: 10),
                    reply('はい、どうぞ。', 'Được, bạn cứ chụp.'),
                    if (_aiFeedback case final ai?) ...[
                      const SizedBox(height: 12),
                      _SceneAiFeedbackCard(
                        key: const ValueKey('scene-ai-feedback'),
                        feedback: ai,
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(checkpoint!.contextLine),
                    const SizedBox(height: 12),
                    const Text('Tiếp theo, hỏi xem có được bật flash không.'),
                    const SizedBox(height: 20),
                    if (code != null) ...[
                      const Text(
                        'Nhập mã trên máy tính trong 2 phút.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        code!,
                        textAlign: TextAlign.center,
                        style: Theme.of(
                          context,
                        ).textTheme.headlineMedium?.copyWith(letterSpacing: 4),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Đang chờ Web nhận bài…',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                    ],
                    action(
                      'Tiếp tục trên điện thoại',
                      stay,
                      icon: Icons.smartphone_outlined,
                    ),
                    if (!busy && selectedSample != null && code == null) ...[
                      const SizedBox(height: 8),
                      comparePhoto(),
                    ],
                    if (transfer && code == null) ...[
                      const SizedBox(height: 4),
                      TextButton.icon(
                        onPressed: busy ? null : publish,
                        icon: const Icon(Icons.laptop_outlined),
                        label: const Text('Học tiếp trên Web'),
                      ),
                    ],
                  ] else ...[
                    if (photo && !wrong) ...[
                      reply('何かご質問はありますか。', 'Bạn có câu hỏi nào không?'),
                      const SizedBox(height: 20),
                    ],
                    if (_checkingAi)
                      const FrogCoach(
                        'Cốm đang đọc và chấm câu của bạn…',
                        tone: CoachTone.hint,
                      )
                    else if (!wrong)
                      FrogCoach(
                        photo
                            ? input
                                  ? 'Hãy hỏi xem bạn có thể chụp bức tranh không.'
                                  : 'Câu nào xin phép tự chụp bức tranh?'
                            : 'Bạn muốn dùng đèn flash ở đây. Hãy hỏi nhân viên.',
                      ),
                    if (wrong) ...[
                      if (fix) ...[
                        reply(
                          photo ? '私が撮るんですか。' : '私が使うんですか。',
                          photo
                              ? 'Bạn muốn tôi chụp hộ à?'
                              : 'Bạn muốn tôi bật giúp à?',
                        ),
                        const SizedBox(height: 16),
                      ],
                      FrogCoach(
                        issue == SceneIssue.uncertain
                            ? 'Mình cùng kiểm tra lại nhé!'
                            : 'Không sao đâu, thử lại nhé!',
                        detail: _aiFeedback == null ? issue!.advice : null,
                        tone: issue == SceneIssue.uncertain
                            ? CoachTone.hint
                            : CoachTone.retry,
                      ),
                      if (_aiFeedback case final ai?) ...[
                        const SizedBox(height: 10),
                        _SceneAiFeedbackCard(
                          key: const ValueKey('scene-ai-feedback'),
                          feedback: ai,
                        ),
                      ],
                      if (fix && !input) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            japanese(turn.stem),
                            TweenAnimationBuilder<double>(
                              duration: duration,
                              tween: Tween(begin: 0, end: 1),
                              builder: (_, v, child) =>
                                  Opacity(opacity: v, child: child),
                              child: Text(
                                'ください',
                                style: TextStyle(
                                  fontSize: 22,
                                  color: colors.error,
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: colors.error,
                                  decorationThickness: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                    const SizedBox(height: 18),
                    if (!input) ...[
                      for (final end
                          in fix ? ['もいいですか', 'ください'] : ['ください', 'もいいですか'])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: colors.surfaceContainerLowest,
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 12,
                              ),
                            ),
                            onPressed: busy
                                ? null
                                : () => submit(
                                    '${turn.stem}$end。',
                                    sample: end == 'ください' ? 1 : 0,
                                  ),
                            child: Text(
                              fix ? end : '${turn.stem}$end。',
                              locale: const Locale('ja'),
                              style: const TextStyle(
                                fontSize: 19,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (fix && selectedSample != null) comparePhoto(),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                if (fix && field.text.isEmpty) {
                                  field.text = turn.stem;
                                }
                                selectedSample = null;
                                typing = true;
                              }),
                        icon: const Icon(Icons.keyboard_outlined),
                        label: const Text('Tự gõ câu khác'),
                      ),
                    ] else if (tiles) ...[
                      Semantics(
                        liveRegion: true,
                        child: Material(
                          color: colors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: parts.isEmpty
                                      ? const Text('Chạm từng cụm để ghép câu')
                                      : japanese(parts.join()),
                                ),
                                IconButton(
                                  tooltip: 'Bỏ cụm cuối',
                                  onPressed: busy || parts.isEmpty
                                      ? null
                                      : () => updateParts(parts.removeLast),
                                  icon: const Icon(Icons.backspace_outlined),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final word in words)
                            OutlinedButton(
                              onPressed: busy || parts.contains(word)
                                  ? null
                                  : () => updateParts(() => parts.add(word)),
                              child: Text(
                                word,
                                locale: const Locale('ja'),
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: busy || parts.isEmpty
                            ? null
                            : () => submit('${parts.join()}。'),
                        child: Text(
                          _checkingAi
                              ? 'Cốm đang chấm…'
                              : wrong
                              ? 'Thử lại'
                              : 'Gửi câu',
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (showSample)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(child: japanese(turn.sample)),
                              ListenButton(turn.sample),
                            ],
                          ),
                        )
                      else
                        TextButton(
                          onPressed: busy ? null : () => useHelp(),
                          child: const Text('Xem câu mẫu'),
                        ),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () =>
                                  updateParts(() => composingWithTiles = false),
                        icon: const Icon(Icons.keyboard_outlined),
                        label: const Text('Quay lại tự gõ'),
                      ),
                    ] else ...[
                      TextField(
                        key: ValueKey('scene-input-${turn.name}'),
                        controller: field,
                        focusNode: inputFocus,
                        maxLines: 3,
                        minLines: 1,
                        maxLength: 200,
                        enabled: !busy,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => submit(field.text),
                        style: const TextStyle(fontSize: 20, height: 1.45),
                        decoration: InputDecoration(
                          errorText: error,
                          errorMaxLines: 5,
                          labelText: 'Tự nhập câu tiếng Nhật',
                          hintText: 'VD: ここで写真を撮ってもいいですか。',
                          counterText: '',
                        ),
                        onChanged: (_) {
                          if (wrong || error != null || _aiFeedback != null) {
                            setState(() {
                              issue = null;
                              _aiFeedback = null;
                              error = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final token in ['。', 'は', 'を', 'も', 'か'])
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: busy
                                  ? null
                                  : () => _insertToken(token),
                              child: Text(token),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      action(
                        _checkingAi
                            ? 'Cốm đang chấm…'
                            : wrong
                            ? 'Thử lại'
                            : 'Gửi câu',
                        () => submit(field.text),
                        icon: Icons.arrow_forward_rounded,
                      ),
                      const SizedBox(height: 8),
                      if (!photo)
                        TextButton.icon(
                          onPressed: busy ? null : () => useHelp(tiles: true),
                          icon: const Icon(Icons.view_module_outlined),
                          label: const Text('Ghép câu có gợi ý'),
                        ),
                      if (showSample)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(child: japanese(turn.sample)),
                              ListenButton(turn.sample),
                            ],
                          ),
                        )
                      else
                        TextButton(
                          onPressed: busy ? null : () => useHelp(),
                          child: const Text('Xem câu mẫu'),
                        ),
                      if (photo)
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  setState(() {
                                    typing = false;
                                    showSample = false;
                                    _aiFeedback = null;
                                    issue = null;
                                    error = null;
                                  });
                                },
                          icon: const Icon(Icons.list_alt),
                          label: const Text('Chọn câu có sẵn'),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      hasAiCoach
                          ? 'AI hỗ trợ chấm câu tự nhập · Không tính điểm'
                          : 'Đối chiếu trên máy · Không tính điểm',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (error != null &&
                      (!input || tiles || ready || done || received))
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SceneAiFeedbackCard extends StatelessWidget {
  const _SceneAiFeedbackCard({super.key, required this.feedback});
  final WritingFeedbackResult feedback;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final type = Theme.of(context).textTheme;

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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: feedback.meaningOk
                      ? tones.primaryFixed
                      : colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  feedback.meaningOk ? 'Ý nghĩa: Đạt' : 'Ý nghĩa: Cần chỉnh',
                  style: type.labelSmall?.copyWith(
                    color: feedback.meaningOk
                        ? tones.onPrimaryFixed
                        : colors.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: feedback.grammarOk
                      ? tones.primaryFixed
                      : colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  feedback.grammarOk
                      ? 'Ngữ pháp: Đúng mẫu'
                      : 'Ngữ pháp: Chưa khớp',
                  style: type.labelSmall?.copyWith(
                    color: feedback.grammarOk
                        ? tones.onPrimaryFixed
                        : colors.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
            const SizedBox(height: 8),
            for (final item in feedback.issuesVi)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: colors.primary)),
                    Expanded(
                      child: SelectableText(
                        item,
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
              child: SelectableText(
                feedback.improvedSentenceJa,
                style: type.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
