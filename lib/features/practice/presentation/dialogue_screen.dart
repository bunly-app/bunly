import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../analysis/domain/ai_coach.dart';
import '../../analysis/domain/grammar_analysis.dart';
import '../../grammar/presentation/listen_button.dart';
import '../../settings/domain/japanese_packs.dart';
import '../domain/dialogue.dart';
import 'echo_sheet.dart';
import 'frog_coach.dart';

class DialogueEntry extends StatelessWidget {
  const DialogueEntry({super.key});
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      Icons.forum_outlined,
      color: Theme.of(context).colorScheme.primary,
    ),
    title: const Text('Đối đáp Nhật · Việt'),
    subtitle: const Text('Phú Sĩ, rạp phim và bảo tàng'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const DialogueScreen()),
    ),
  );
}

class DialogueScreen extends ConsumerStatefulWidget {
  const DialogueScreen({super.key});
  @override
  ConsumerState<DialogueScreen> createState() => _DialogueState();
}

class _DialogueState extends ConsumerState<DialogueScreen> {
  static const _uuid = Uuid();
  final field = TextEditingController(), scroll = ScrollController();
  late final mic = ref.read(speakTurnProvider);
  final answers = <String>[];
  final retried = <int>{};
  Dialogue scene = Dialogue.trip;
  Exchange? get turn =>
      answers.length < scene.turns.length ? scene.turns[answers.length] : null;
  bool? japanese, vietnamese;
  bool recording = false, showAnswer = false;
  bool autoPlay = false;
  String? message;
  CoachTone? reaction;
  int session = 0;
  List<String> tiles = [];
  bool _loadingAiHint = false;
  DialogueHintResult? _aiHint;
  String? _aiHintError;
  @override
  void initState() {
    super.initState();
    prepare();
    checkMic();
  }

  void prepare() {
    message = null;
    reaction = null;
    showAnswer = false;
    _loadingAiHint = false;
    _aiHint = null;
    _aiHintError = null;
    field.clear();
    tiles = [...?turn?.pieces]..shuffle();
    if (tiles.length > 1 && tiles.join() == turn?.pieces.join()) {
      tiles.add(tiles.removeAt(0));
    }
  }

  Future<void> checkMic() async {
    final ja = await mic.enabled(false);
    if (!mounted) return;
    final vi = await mic.enabled(true);
    if (mounted) {
      setState(() {
        japanese = ja;
        vietnamese = vi;
      });
    }
  }

  @override
  void dispose() {
    if (recording) unawaited(mic.cancel());
    field.dispose();
    scroll.dispose();
    super.dispose();
  }

  void changeScene(Dialogue value) {
    FocusScope.of(context).unfocus();
    setState(() {
      scene = value;
      answers.clear();
      retried.clear();
      prepare();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void submit() {
    if (recording || turn == null) return;
    FocusScope.of(context).unfocus();
    final input = field.text.trim();
    final hint = turn!.check(input);
    setState(() {
      if (hint != null) {
        message = hint;
        reaction = CoachTone.retry;
        retried.add(answers.length);
      } else {
        answers.add(input);
        prepare();
        reaction = CoachTone.correct;
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    });
  }

  Future<void> speak(bool vi) async {
    if (recording || turn == null) return;
    FocusScope.of(context).unfocus();
    final id = ++session;
    setState(() {
      recording = true;
      message = null;
      reaction = null;
    });
    final draft = field.value;
    final words = await mic(vi);
    if (!mounted || session != id) return;
    setState(() {
      recording = false;
      if (words == null || words.trim().isEmpty) {
        message =
            'Chưa nhận được câu. Nếu vừa cấp quyền, chạm mic lần nữa hoặc ghép câu.';
      } else if (vi) {
        message = '“$words”\n${turn!.coach(words)}';
      } else {
        if (field.value != draft) return;
        final range = draft.selection.isValid
            ? draft.selection
            : TextSelection.collapsed(offset: draft.text.length);
        final text = draft.text.replaceRange(range.start, range.end, words);
        if (text.length > 96) {
          message = 'Câu quá dài. Hãy nói một đoạn ngắn hơn.';
          return;
        }
        field.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(
            offset: range.start + words.length,
          ),
        );
        message = 'Kiểm tra câu vừa nghe rồi nhấn Trả lời.';
      }
    });
  }

  Future<void> _requestAiHint(Exchange line) async {
    final useCase = ref.read(getDialogueHintProvider);
    if (useCase == null || _loadingAiHint) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loadingAiHint = true;
      _aiHintError = null;
    });
    try {
      final result = await useCase(
        requestId: _uuid.v4(),
        sceneTitle: scene.title,
        goalVi: line.goal,
        promptJa: line.prompt,
        promptVi: line.subtitle,
        sampleJa: line.sample,
        learnerAttempt: field.text.trim(),
      );
      if (!mounted) return;
      setState(() => _aiHint = result);
    } on AnalysisException catch (e) {
      if (!mounted) return;
      setState(() => _aiHintError = e.message ?? 'Chưa thể gợi ý lúc này.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _aiHintError = 'Chưa thể kết nối trợ lý AI lúc này.');
    } finally {
      if (mounted) setState(() => _loadingAiHint = false);
    }
  }

  void cancel() {
    session++;
    unawaited(mic.cancel());
    setState(() => recording = false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      japanesePacksControllerProvider.select((s) => s.speech.isReady),
      (prev, next) {
        if (next && prev != true) {
          unawaited(checkMic());
        }
      },
    );
    final speechPack = ref.watch(
      japanesePacksControllerProvider.select((s) => s.speech),
    );
    final theme = Theme.of(context), colors = theme.colorScheme;
    final line = turn;
    final total = scene.turns.length;
    final prompt = line?.prompt ?? scene.ending;
    final audio = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final hasMic = japanese == true || vietnamese == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đối đáp Nhật · Việt'),
        actions: [
          if (reaction == null && message == null) const CoachAvatar(),
          if (audio && ref.watch(samplePackProvider))
            IconButton(
              tooltip: autoPlay ? 'Tắt tự đọc câu mới' : 'Tự đọc câu mới',
              onPressed: recording
                  ? null
                  : () => setState(() => autoPlay = !autoPlay),
              icon: Icon(
                autoPlay ? Icons.volume_up_rounded : Icons.volume_off_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in Dialogue.values)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(item.title),
                        selected: item == scene,
                        onSelected: recording
                            ? null
                            : (selected) {
                                if (selected) changeScene(item);
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: answers.length / total,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 18),
                if (line == null)
                  const FrogCoach(
                    'Bạn đã đi hết cuộc hội thoại rồi!',
                    tone: CoachTone.finish,
                  )
                else if (reaction == CoachTone.correct)
                  FrogCoach(
                    retried.contains(answers.length - 1)
                        ? 'Bạn sửa được rồi! Tiếp tục nhé!'
                        : 'Đáp đúng rồi! Mình nói tiếp nhé!',
                    key: ValueKey(answers.length),
                    tone: CoachTone.correct,
                  ),
                if (answers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                    child: Text(
                      answers.last,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                TweenAnimationBuilder<double>(
                  key: ValueKey(prompt),
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(
                    milliseconds: MediaQuery.disableAnimationsOf(context)
                        ? 0
                        : 280,
                  ),
                  builder: (_, v, child) => Opacity(
                    opacity: v,
                    child: Transform.translate(
                      offset: Offset(-18 * (1 - v), 0),
                      child: child,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(22),
                        bottomLeft: Radius.circular(22),
                        bottomRight: Radius.circular(22),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prompt,
                          locale: const Locale('ja'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          line?.subtitle ?? scene.translation,
                          style: TextStyle(color: colors.onPrimaryContainer),
                        ),
                        if (!recording)
                          ListenButton(
                            prompt,
                            foreground: colors.onPrimaryContainer,
                            key: ValueKey((prompt, autoPlay)),
                            expanded: true,
                            autoPlay: autoPlay && audio && message == null,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (line == null) ...[
                  Text(
                    'Đã đáp đủ $total lượt',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text('Số lượt đã thử lại · ${retried.length}'),
                  const SizedBox(height: 8),
                  for (final (i, exchange) in scene.turns.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(exchange.subtitle),
                      subtitle: Text(answers[i]),
                      trailing: ListenButton(exchange.sample),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => changeScene(
                      Dialogue.values[(scene.index + 1) %
                          Dialogue.values.length],
                    ),
                    child: const Text('Tình huống tiếp theo'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => changeScene(scene),
                    child: const Text('Luyện lại'),
                  ),
                ] else ...[
                  Text(line.goal, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  TextField(
                    controller: field,
                    enabled: !recording,
                    maxLength: 96,
                    maxLines: 2,
                    minLines: 1,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    decoration: InputDecoration(
                      hintText: 'Gõ tiếng Nhật hoặc ghép bên dưới',
                      counterText: '',
                      suffixIcon: IconButton(
                        tooltip: 'Xóa câu',
                        onPressed: recording ? null : () => setState(prepare),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    onChanged: (_) {
                      if (message != null || reaction != null) {
                        setState(() {
                          message = null;
                          reaction = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (recording)
                    FilledButton.tonalIcon(
                      onPressed: cancel,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('Dừng nghe mic'),
                    )
                  else ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final part in tiles)
                          ActionChip(
                            label: Text(part),
                            onPressed: () => setState(() {
                              if (field.text.length + part.length > 96) return;
                              field.text += part;
                              tiles.remove(part);
                              message = null;
                              reaction = null;
                            }),
                          ),
                      ],
                    ),
                    if (hasMic) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (japanese == true)
                            TextButton.icon(
                              onPressed: () => speak(false),
                              icon: const Icon(Icons.mic_none),
                              label: const Text('Đáp tiếng Nhật'),
                            ),
                          if (vietnamese == true)
                            TextButton.icon(
                              onPressed: () => speak(true),
                              icon: const Icon(Icons.tips_and_updates_outlined),
                              label: const Text('Nói ý tiếng Việt'),
                            ),
                        ],
                      ),
                    ],
                    if (message != null) ...[
                      const SizedBox(height: 8),
                      FrogCoach(
                        reaction == CoachTone.retry
                            ? 'Thử một cách nói khác nhé!'
                            : message!,
                        detail: reaction == CoachTone.retry ? message : null,
                        tone: reaction ?? CoachTone.hint,
                      ),
                    ],
                    if (ref.watch(getDialogueHintProvider) != null &&
                        (message != null ||
                            field.text.trim().isNotEmpty ||
                            _aiHint != null)) ...[
                      const SizedBox(height: 6),
                      if (_aiHint case final hint?)
                        Container(
                          key: const ValueKey('dialogue-ai-hint-card'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: BunlyTones.of(
                                context,
                              ).subtleBorder.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gợi ý cách nói tự nhiên',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                hint.feedbackVi,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: BunlyTones.of(
                                    context,
                                  ).primaryFixed.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SelectableText(
                                      hint.suggestedJa,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            locale: const Locale('ja'),
                                          ),
                                    ),
                                    if (hint.readingNoteVi.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      SelectableText(
                                        hint.readingNoteVi,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        TextButton.icon(
                          key: const ValueKey('dialogue-ai-hint-btn'),
                          onPressed: _loadingAiHint
                              ? null
                              : () => _requestAiHint(line),
                          icon: _loadingAiHint
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.auto_awesome_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _loadingAiHint
                                ? 'Đang gợi ý…'
                                : 'Nhờ AI gợi ý cách nói tự nhiên',
                          ),
                        ),
                      if (_aiHintError != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _aiHintError!,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: submit,
                      child: const Text('Trả lời'),
                    ),
                    if (showAnswer) ...[
                      const SizedBox(height: 12),
                      Text(
                        line.sample,
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      ListenButton(line.sample, expanded: true),
                    ] else ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(() => showAnswer = true),
                        child: const Text('Xem câu mẫu'),
                      ),
                    ],
                    const SizedBox(height: 4),
                    EchoButton(line.sample, line.goal),
                    if (!hasMic && speechPack.canRetry) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => unawaited(
                          ref
                              .read(japanesePacksControllerProvider.notifier)
                              .retryPack(JapanesePackKind.speech),
                        ),
                        child: const Text(
                          'Thử tải lại gói nhận giọng tiếng Nhật',
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      hasMic
                          ? 'Mic theo lượt trên máy · Đối chiếu theo mẫu'
                          : speechPack.isWorking
                          ? 'Đang tự động cài gói nhận giọng tiếng Nhật trên máy${speechPack.progress != null ? ' (${(speechPack.progress!.clamp(0.0, 1.0) * 100).round()}%)' : ''}…'
                          : audio && japanese != null
                          ? 'Máy chưa có nhận dạng giọng ngoại tuyến. Bạn có thể thu và tự nghe lại.'
                          : 'Luyện theo mẫu · Không lưu câu trả lời',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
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
