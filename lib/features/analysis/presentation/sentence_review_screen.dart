import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/bunly_theme.dart';
import '../../../app/providers.dart';
import '../../auth/domain/auth_repository.dart';
import '../../learning/presentation/learning_widgets.dart';
import '../../ocr/domain/ocr_draft.dart';
import '../../ocr/domain/speech_draft.dart';
import '../domain/grammar_analysis.dart';
import 'sentence_result_screen.dart';

class SentenceReviewScreen extends ConsumerStatefulWidget {
  const SentenceReviewScreen({super.key, this.initialText = ''});
  final String initialText;

  @override
  ConsumerState<SentenceReviewScreen> createState() =>
      _SentenceReviewScreenState();
}

class _SentenceReviewScreenState extends ConsumerState<SentenceReviewScreen> {
  static const _uuid = Uuid();
  late final TextEditingController text;
  final focus = FocusNode();
  final _pageScroll = ScrollController();
  final _inputAnchor = GlobalKey();
  late final AnalysisRequestSession _requestSession;

  String? _ownerId;
  bool scanning = false;
  bool listening = false;
  bool submitting = false;
  String? _pendingText;
  bool get pendingProcessing =>
      _pendingText == normalizeAnalysisText(text.text);
  bool _quotaDenied = false;
  int _session = 0;

  bool get _busy => submitting || scanning || listening;
  bool _validLength(int max) {
    final count = normalizeAnalysisText(text.text).runes.length;
    return count > 0 && count <= max && !hasUnpairedSurrogates(text.text);
  }

  bool _aiAllowed(AnalysisQuotaStatus? quota, bool offline) =>
      !offline &&
      _validLength(analysisMaxCodepoints) &&
      (pendingProcessing ||
          (!_quotaDenied &&
              (quota == null ||
                  (quota.hasEntitlement && quota.remainingQuota > 0))));
  bool ocrApplied = false;
  bool voiceApplied = false;
  OcrDraft? lastOcrDraft;
  SpeechDraft? lastSpeechDraft;
  String? error;
  String? ocrWarning;

  @override
  void initState() {
    super.initState();
    text = TextEditingController(text: widget.initialText);
    _requestSession = AnalysisRequestSession();
    _ownerId = ref.read(userProvider).valueOrNull?.id;
  }

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    _pageScroll.dispose();
    super.dispose();
  }

  void _resetForOwner(String? newOwnerId) {
    _session++;
    _pendingText = null;
    _quotaDenied = false;
    _ownerId = newOwnerId;
    text.text = widget.initialText;
    _requestSession.reset();
    scanning = false;
    listening = false;
    submitting = false;

    ocrApplied = false;
    voiceApplied = false;
    lastOcrDraft = null;
    lastSpeechDraft = null;
    error = null;
    ocrWarning = null;
  }

  void _chooseSample(String sample) {
    setState(() {
      text.value = TextEditingValue(
        text: sample,
        selection: TextSelection.collapsed(offset: sample.length),
      );
      ocrApplied = false;
      voiceApplied = false;
      lastOcrDraft = null;
      lastSpeechDraft = null;
      error = null;
      ocrWarning = null;
    });
    // The first section can have been evicted from the lazy list.
    if (_inputAnchor.currentContext == null && _pageScroll.hasClients) {
      _pageScroll.jumpTo(_pageScroll.position.minScrollExtent);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _inputAnchor.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignment: .18,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 230),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void insert(String value) {
    final selection = text.selection;
    final start = selection.isValid ? selection.start : text.text.length;
    final end = selection.isValid ? selection.end : text.text.length;
    text.value = TextEditingValue(
      text: text.text.replaceRange(start, end, value),
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    focus.requestFocus();
    setState(() {
      error = null;
      ocrWarning = null;
    });
  }

  Future<void> _scanOcr(OcrSource source) async {
    if (_busy) return;
    final session = _session;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      scanning = true;
      error = null;
      ocrWarning = null;
    });
    try {
      final draft = await ref.read(scanJapaneseTextProvider)(source);
      if (!mounted || session != _session) return;
      if (draft == null) {
        return;
      }
      if (draft.text.trim().isEmpty) {
        setState(() {
          ocrWarning =
              'Không nhận diện được chữ tiếng Nhật rõ ràng từ ảnh. Bạn có thể chụp lại nơi đủ sáng hoặc nhập tay.';
        });
        return;
      }
      setState(() {
        text.text = draft.text;
        text.selection = TextSelection.collapsed(offset: text.text.length);
        ocrApplied = true;
        voiceApplied = false;
        lastOcrDraft = draft;
        lastSpeechDraft = null;
      });
    } on OcrException catch (e) {
      if (mounted && session == _session) {
        setState(() => ocrWarning = e.message);
      }
    } catch (_) {
      if (mounted && session == _session) {
        setState(
          () => ocrWarning =
              'Chưa thể đọc ảnh trên thiết bị lúc này. Bạn vẫn có thể nhập câu thủ công.',
        );
      }
    } finally {
      if (mounted && session == _session) setState(() => scanning = false);
    }
  }

  Future<void> _listenVoice() async {
    if (_busy) return;
    final session = _session;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      listening = true;
      error = null;
      ocrWarning = null;
    });
    try {
      final draft = await ref.read(listenJapaneseSpeechProvider)();
      if (!mounted || session != _session) return;
      if (draft == null) {
        return;
      }
      setState(() {
        text.text = draft.text;
        text.selection = TextSelection.collapsed(offset: text.text.length);
        voiceApplied = true;
        ocrApplied = false;
        lastSpeechDraft = draft;
        lastOcrDraft = null;
      });
    } on SpeechException catch (e) {
      if (mounted && session == _session) {
        setState(() => ocrWarning = e.message);
      }
    } catch (_) {
      if (mounted && session == _session) {
        setState(
          () => ocrWarning =
              'Chưa thể nhận diện giọng nói lúc này. Bạn vẫn có thể nhập tay hoặc quét ảnh.',
        );
      }
    } finally {
      if (mounted && session == _session) setState(() => listening = false);
    }
  }

  Future<void> _analyzeAi({required bool retry}) async {
    // A fast failure can change the action before its new label is painted.
    if (retry != pendingProcessing) return;
    final useCase = ref.read(analyzeGrammarSentenceProvider);
    if (useCase == null ||
        _busy ||
        !ref.read(configProvider).connected ||
        !_aiAllowed(
          ref.read(analysisQuotaProvider).valueOrNull,
          ref.read(validatedNetworkProvider).valueOrNull == false,
        )) {
      return;
    }
    final session = _session;
    final draft = text.text;
    final normalized = normalizeAnalysisText(draft);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      if (_pendingText != normalized) _pendingText = null;
      final requestId = _requestSession.resolveIdForText(draft, _uuid.v4);
      GrammarAnalysisResult result;
      try {
        result = await useCase(draftText: draft, requestId: requestId);
      } on AnalysisException catch (e) {
        if (e.kind == AnalysisFailureKind.processing) {
          // Single bounded retry with the exact same idempotency request_id.
          await Future<void>.delayed(const Duration(milliseconds: 1400));
          if (!mounted || session != _session) return;
          if (ref.read(validatedNetworkProvider).valueOrNull == false) rethrow;
          result = await useCase(draftText: draft, requestId: requestId);
        } else {
          rethrow;
        }
      }
      if (!mounted || session != _session) return;
      _pendingText = null;
      _requestSession.reset();
      ref.invalidate(analysisQuotaProvider);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SentenceResultScreen(analysis: result, sourceIsOcr: ocrApplied),
        ),
      );
    } on FormatException catch (e) {
      if (mounted && session == _session) setState(() => error = e.message);
    } on AnalysisException catch (e) {
      if (!mounted || session != _session) return;
      if (e.kind == AnalysisFailureKind.quotaExceeded ||
          e.kind == AnalysisFailureKind.requestConflict) {
        ref.invalidate(analysisQuotaProvider);
      }
      if (e.kind == AnalysisFailureKind.requestConflict ||
          e.kind == AnalysisFailureKind.invalidInput) {
        _requestSession.reset();
      }
      setState(() {
        error = e.message;
        _pendingText =
            e.kind == AnalysisFailureKind.processing ||
                e.kind == AnalysisFailureKind.timeout
            ? normalized
            : null;
        if (e.kind == AnalysisFailureKind.quotaExceeded) _quotaDenied = true;
      });
    } catch (_) {
      if (mounted && session == _session) {
        setState(
          () => error =
              'Chưa hoàn tất phân tích câu. Bản nháp vẫn được giữ nguyên để bạn thử lại.',
        );
      }
    } finally {
      if (mounted && session == _session) setState(() => submitting = false);
    }
  }

  Future<void> previewLocal() async {
    if (_busy || !_validLength(2000)) return;
    final session = _session;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final result = await ref.read(previewSentenceProvider)(text.text);
      if (!mounted || session != _session) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SentenceResultScreen(result: result, sourceIsOcr: ocrApplied),
        ),
      );
    } on FormatException catch (e) {
      if (mounted && session == _session) setState(() => error = e.message);
    } catch (_) {
      if (mounted && session == _session) {
        setState(() => error = 'Chưa đọc được kho ví dụ. Bạn có thể thử lại.');
      }
    } finally {
      if (mounted && session == _session) setState(() => submitting = false);
    }
  }

  String _formatResetUtc(DateTime utc) {
    final hh = utc.hour.toString().padLeft(2, '0');
    final mm = utc.minute.toString().padLeft(2, '0');
    return '${utc.day}/${utc.month} $hh:$mm UTC';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppUser?>>(userProvider, (_, next) {
      final nextId = next.valueOrNull?.id;
      if (nextId != _ownerId && mounted) {
        setState(() => _resetForOwner(nextId));
      }
    });

    final catalog = ref.watch(catalogProvider);
    final config = ref.watch(configProvider);
    final analyzeUseCase = ref.watch(analyzeGrammarSentenceProvider);
    final isAiConnected = config.connected && analyzeUseCase != null;
    final quota = isAiConnected
        ? ref.watch(analysisQuotaProvider)
        : const AsyncData<AnalysisQuotaStatus?>(null);

    final offline =
        isAiConnected &&
        ref.watch(validatedNetworkProvider).valueOrNull == false;
    if (isAiConnected) {
      ref.listen(analysisQuotaProvider, (_, next) {
        final result = next.asData?.value;
        if (result != null) {
          final denied = !result.hasEntitlement || result.remainingQuota <= 0;
          if (_quotaDenied != denied) setState(() => _quotaDenied = denied);
        }
      });
    }
    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final samples = catalog.hasValue && !catalog.hasError && !catalog.isLoading
        ? catalog.requireValue.points
              .expand((point) => point.examples)
              .map((example) => example.japanese)
              .toList()
        : const <String>[];
    final charCount = normalizeAnalysisText(text.text).runes.length;
    final busy = _busy;
    final canPreview = _validLength(2000);
    final canAnalyze = _aiAllowed(quota.valueOrNull, offline);
    final preferLocal = isAiConnected && !canAnalyze;
    final theme = Theme.of(context);
    final caption = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final retry = pendingProcessing;
    final primaryAction = FilledButton.icon(
      key: const ValueKey('sentence-primary-cta'),
      onPressed: busy || !(isAiConnected ? canAnalyze : canPreview)
          ? null
          : isAiConnected
          ? () => _analyzeAi(retry: retry)
          : previewLocal,
      style: preferLocal
          ? FilledButton.styleFrom(
              backgroundColor: colors.surface,
              foregroundColor: colors.primary,
              side: BorderSide(color: colors.outline),
            )
          : null,
      icon: submitting
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              isAiConnected ? Icons.auto_awesome : Icons.find_in_page_outlined,
            ),
      label: isAiConnected
          ? Text(
              pendingProcessing
                  ? 'Kiểm tra lại kết quả AI'
                  : 'Phân tích ngữ pháp AI',
              textAlign: TextAlign.center,
            )
          : const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Xác nhận và đối chiếu mẫu', textAlign: TextAlign.center),
                Text('Trên máy', style: TextStyle(fontSize: 14)),
              ],
            ),
    );
    final localAction = TextButton.icon(
      key: const ValueKey('sentence-offline-ai-cta'),
      onPressed: busy || !canPreview ? null : previewLocal,
      icon: const Icon(Icons.find_in_page_outlined, size: 18),
      style: preferLocal ? theme.filledButtonTheme.style : null,
      label: const Text('Gợi ý ngữ pháp trên máy', textAlign: TextAlign.center),
    );

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final available =
        MediaQuery.sizeOf(context).height -
        keyboard -
        MediaQuery.paddingOf(context).vertical -
        kToolbarHeight;
    final inlineActions = available < 240;
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offline)
          Semantics(
            liveRegion: true,
            child: const Text('Cần kết nối mạng để phân tích AI.'),
          ),
        if (error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ),
        if (preferLocal) ...[localAction, const SizedBox(height: 8)],
        primaryAction,
        if (isAiConnected && !preferLocal) ...[
          const SizedBox(height: 8),
          localAction,
        ],
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Kiểm tra câu')),
      bottomNavigationBar: inlineActions
          ? null
          : Container(
              margin: EdgeInsets.only(bottom: keyboard),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(
                    color: tones.subtleBorder.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 640,
                      maxHeight: available * .48,
                    ),
                    child: SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: actions,
                    ),
                  ),
                ),
              ),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: LearningPage(
            storageKey: 'sentence-review',
            controller: _pageScroll,
            children: [
              LearningSection(
                children: [
                  Text('Chọn cách nhập câu', style: heading),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked =
                          constraints.maxWidth <
                          3 * MediaQuery.textScalerOf(context).scale(84) + 16;
                      final width = stacked
                          ? constraints.maxWidth
                          : (constraints.maxWidth - 16) / 3;
                      final style = OutlinedButton.styleFrom(
                        minimumSize: Size(width, 52),
                        maximumSize: Size(width, double.infinity),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                      );
                      Widget method(IconData icon, String label) => Flex(
                        direction: stacked ? Axis.horizontal : Axis.vertical,
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 22),
                          const SizedBox(height: 4, width: 8),
                          if (stacked)
                            Flexible(child: Text(label))
                          else
                            Text(label, textAlign: TextAlign.center),
                        ],
                      );
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            style: style,
                            key: const ValueKey('ocr-camera-button'),
                            onPressed: busy
                                ? null
                                : () => _scanOcr(OcrSource.camera),
                            child: method(
                              Icons.photo_camera_outlined,
                              'Chụp ảnh',
                            ),
                          ),
                          OutlinedButton(
                            style: style,
                            key: const ValueKey('ocr-gallery-button'),
                            onPressed: busy
                                ? null
                                : () => _scanOcr(OcrSource.gallery),
                            child: method(
                              Icons.photo_library_outlined,
                              'Chọn ảnh',
                            ),
                          ),
                          OutlinedButton(
                            style: style,
                            key: const ValueKey('voice-input-button'),
                            onPressed: busy ? null : _listenVoice,
                            child: method(Icons.mic_outlined, 'Nói'),
                          ),
                        ],
                      );
                    },
                  ),
                  if (scanning || listening) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                    const SizedBox(height: 6),
                    Text(
                      listening
                          ? 'Đang nghe tiếng Nhật…'
                          : 'Đang đọc chữ Nhật trên máy…',
                      style: caption,
                    ),
                  ],
                  if (ocrWarning != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        ocrWarning!,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text('Nhập hoặc dán câu', style: heading),
                      Text('$charCount ký tự', style: caption),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    key: _inputAnchor,
                    child: TextField(
                      key: const ValueKey('sentence-input'),
                      controller: text,
                      focusNode: focus,
                      enabled: !busy,
                      minLines: 3,
                      maxLines: 7,
                      style: const TextStyle(fontSize: 20, height: 1.5),
                      decoration: const InputDecoration(
                        hintText: 'Câu tiếng Nhật…',
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {
                        error = null;
                      }),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAiConnected
                        ? 'Trên máy tối đa 2.000 · AI tối đa 1.000 ký tự'
                        : 'Trên máy tối đa 2.000 ký tự',
                    style: caption,
                  ),
                  if (charCount > 2000 ||
                      (isAiConnected && charCount > analysisMaxCodepoints))
                    Text(
                      charCount > 2000
                          ? 'Hãy rút ngắn câu còn tối đa 2.000 ký tự để kiểm tra trên máy.'
                          : 'Câu vượt giới hạn AI. Bạn vẫn có thể kiểm tra trên máy.',
                      style: caption?.copyWith(
                        color: colors.tertiary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    isAiConnected
                        ? 'Ảnh được đọc trên máy. Chỉ văn bản bạn xác nhận mới được gửi khi chọn phân tích AI.'
                        : config.connected
                        ? 'Ảnh và câu được đối chiếu trên máy.'
                        : 'Bản demo · Đọc ảnh và đối chiếu câu trên máy.',
                    style: caption,
                  ),
                  if (isAiConnected) ...[
                    const SizedBox(height: 10),
                    _QuotaBanner(
                      quota: quota,
                      formatResetUtc: _formatResetUtc,
                      onRetry: () => ref.invalidate(analysisQuotaProvider),
                    ),
                  ],
                  if (ocrApplied && ocrWarning == null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Đã điền chữ từ OCR trên thiết bị. Hãy kiểm tra lại chữ Hán và trợ từ.',
                      style: caption,
                    ),
                    if (lastOcrDraft != null) ...[
                      const SizedBox(height: 8),
                      _OcrDiagnosticsBar(
                        draft: lastOcrDraft!,
                        onSelectSentence: busy
                            ? null
                            : (sentence) => setState(() {
                                text.text = sentence;
                                text.selection = TextSelection.collapsed(
                                  offset: text.text.length,
                                );
                                error = null;
                              }),
                      ),
                    ],
                  ],
                  if (voiceApplied && ocrWarning == null) ...[
                    const SizedBox(height: 12),
                    Text('Bản chép tiếng Nhật từ giọng nói', style: heading),
                    if (lastSpeechDraft != null)
                      Text(
                        lastSpeechDraft!.text,
                        style: const TextStyle(fontSize: 20, height: 1.5),
                      ),
                    Text(
                      'Rà lại bản chép và sửa câu trong ô nhập trước khi xác nhận.',
                      style: caption,
                    ),
                    if (lastSpeechDraft != null) ...[
                      const SizedBox(height: 8),
                      _SpeechDiagnosticsBar(
                        draft: lastSpeechDraft!,
                        onSelectAlternative: busy
                            ? null
                            : (alt) => setState(() {
                                text.text = alt;
                                text.selection = TextSelection.collapsed(
                                  offset: text.text.length,
                                );
                                error = null;
                              }),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  Text('Chèn nhanh', style: caption),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final char in ['。', '、', 'は', 'が', 'へ'])
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                          ),
                          onPressed: busy ? null : () => insert(char),
                          child: Text(
                            char,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (widget.initialText.isNotEmpty)
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  text.text = widget.initialText;
                                  error = null;
                                }),
                          icon: const Icon(Icons.undo, size: 16),
                          label: const Text('Khôi phục câu ban đầu'),
                        ),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () {
                                setState(() {
                                  text.clear();
                                  ocrApplied = false;
                                  lastOcrDraft = null;
                                  error = null;
                                  ocrWarning = null;
                                });
                                focus.requestFocus();
                              },
                        icon: const Icon(Icons.keyboard_outlined, size: 16),
                        label: const Text('Xóa để nhập tay'),
                      ),
                    ],
                  ),
                ],
              ),
              if (inlineActions) ...[const SizedBox(height: 12), actions],
              const SizedBox(height: 24),
              LearningSection(
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_stories, size: 18, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Thử với câu trong kho', style: heading),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (catalog.isLoading)
                    const LinearProgressIndicator()
                  else if (catalog.hasError)
                    TextButton.icon(
                      onPressed: () => ref.invalidate(catalogProvider),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Thử tải lại ví dụ'),
                    )
                  else if (samples.isEmpty)
                    const Text('Kho hiện tại chưa có câu ví dụ.')
                  else
                    for (final sample in samples.take(3))
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: text.text == sample
                              ? tones.primaryFixed
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          title: Text(
                            sample,
                            style: const TextStyle(fontSize: 20, height: 1.5),
                          ),
                          subtitle: text.text == sample
                              ? Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    'Đã điền vào ô nhập',
                                    style: caption,
                                  ),
                                )
                              : null,
                          trailing: Icon(
                            text.text == sample
                                ? Icons.check_circle_outline
                                : Icons.north_west,
                            size: 20,
                            color: colors.primary,
                          ),
                          onTap: busy ? null : () => _chooseSample(sample),
                        ),
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OcrDiagnosticsBar extends StatelessWidget {
  const _OcrDiagnosticsBar({
    required this.draft,
    required this.onSelectSentence,
  });

  final OcrDraft draft;
  final ValueChanged<String>? onSelectSentence;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tier = draft.confidenceTier;
    final confValue = draft.minConfidence ?? draft.averageConfidence;
    final lowLines = draft.lowConfidenceLines;
    final warningBg = Theme.of(context).brightness == Brightness.light
        ? colors.surface
        : Color.alphaBlend(
            colors.tertiaryContainer.withValues(alpha: .2),
            colors.surface,
          );
    final (Color badgeBg, Color badgeFg, IconData badgeIcon) = switch (tier) {
      OcrConfidenceTier.high => (
        colors.surface,
        colors.primary,
        Icons.check_circle_outline,
      ),
      OcrConfidenceTier.medium => (
        warningBg,
        colors.tertiary,
        Icons.warning_amber_rounded,
      ),
      OcrConfidenceTier.low => (
        warningBg,
        colors.tertiary,
        Icons.find_in_page_outlined,
      ),
      OcrConfidenceTier.unknown => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
        Icons.help_outline,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Container(
              key: const ValueKey('ocr-confidence-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(badgeIcon, size: 20, color: badgeFg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      confValue == null
                          ? 'Thiết bị không cung cấp độ tin cậy'
                          : 'Độ tin cậy OCR: ${ocrConfidenceLabel(tier)} (${(confValue * 100).round()}%)',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: badgeFg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (draft.wasPostProcessed)
              Container(
                key: const ValueKey('ocr-postprocessed-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'Đã làm sạch khoảng trắng/ngắt dòng',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        if (lowLines.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('ocr-low-confidence-warning'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: warningBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: colors.tertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kiểm tra lại các dòng OCR sau',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: colors.tertiary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final line in lowLines)
                  Text(
                    line.confidence == null
                        ? line.text
                        : '${line.text} (${(line.confidence! * 100).round()}%)',
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.5,
                      color: colors.tertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (draft.candidateSentences.length > 1) ...[
          const SizedBox(height: 8),
          Text(
            'Chọn một câu để sửa',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final sentence in draft.candidateSentences)
                ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(
                    sentence,
                    style: const TextStyle(fontSize: 20, height: 1.5),
                  ),
                  onPressed: onSelectSentence == null
                      ? null
                      : () => onSelectSentence!(sentence),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SpeechDiagnosticsBar extends StatelessWidget {
  const _SpeechDiagnosticsBar({
    required this.draft,
    required this.onSelectAlternative,
  });

  final SpeechDraft draft;
  final ValueChanged<String>? onSelectAlternative;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final conf = draft.confidence;
    final tier = draft.confidenceTier;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: const ValueKey('speech-confidence-badge'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mic, size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  conf != null
                      ? 'Độ tin cậy giọng nói: ${ocrConfidenceLabel(tier)} (${(conf * 100).round()}%)'
                      : 'Thiết bị không cung cấp độ tin cậy',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (draft.alternatives.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Chọn cách viết khác',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final alt in draft.alternatives)
                ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(
                    alt,
                    style: const TextStyle(fontSize: 20, height: 1.5),
                  ),
                  onPressed: onSelectAlternative == null
                      ? null
                      : () => onSelectAlternative!(alt),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _QuotaBanner extends StatelessWidget {
  const _QuotaBanner({
    required this.quota,
    required this.formatResetUtc,
    required this.onRetry,
  });

  final AsyncValue<AnalysisQuotaStatus?> quota;
  final String Function(DateTime) formatResetUtc;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: quota.when(
        skipLoadingOnRefresh: false,
        loading: () => Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đang kiểm tra hạn mức AI…',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
        error: (_, _) => Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Chưa đọc được hạn mức AI lúc này.',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            TextButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
        data: (status) {
          if (status == null) {
            return Text(
              'Chưa có thông tin hạn mức AI.',
              style: Theme.of(context).textTheme.labelMedium,
            );
          }
          final canAnalyze = status.hasEntitlement && status.remainingQuota > 0;
          final resetText = ' · Đặt lại: ${formatResetUtc(status.resetAtUtc)}';
          final reserved = status.reservedToday > 0
              ? ' · Đang xử lý: ${status.reservedToday}'
              : '';
          final remaining = canAnalyze
              ? 'AI còn ${status.remainingQuota}/${status.dailyLimit} lượt'
              : 'Đã hết lượt AI';
          final text = !status.hasEntitlement
              ? 'Tài khoản chưa có quyền dùng AI.'
              : '$remaining$reserved$resetText';
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                canAnalyze ? Icons.bolt_outlined : Icons.block_outlined,
                size: 16,
                color: canAnalyze ? colors.primary : colors.tertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
