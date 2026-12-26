import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../ocr/domain/sign_reading.dart';
import '../../ocr/presentation/sign_picker.dart';
import '../../ocr/presentation/sign_check_screen.dart';
import '../../ocr/presentation/region_screen.dart';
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
import '../domain/sentence_preview.dart' show previewMaxCodepoints;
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
  late final AnalysisRequestSession _requestSession;

  String? _ownerId;
  int generation = 0;
  bool cropFirst = false;
  // Only the last explicitly picked image, in RAM while editing this sentence.
  Uint8List? correctionImage;
  bool scanning = false;
  bool listening = false;
  bool submitting = false;
  bool pendingProcessing = false;
  bool ocrApplied = false;
  bool voiceApplied = false;
  OcrDraft? lastOcrDraft;
  SignReading? lastSign;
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
    correctionImage = null;
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  void _resetForOwner(String? newOwnerId) {
    _ownerId = newOwnerId;
    correctionImage = null;
    lastSign = null;
    generation++;
    text.text = widget.initialText;
    _requestSession.reset();
    scanning = false;
    listening = false;
    submitting = false;
    pendingProcessing = false;
    ocrApplied = false;
    voiceApplied = false;
    lastOcrDraft = null;
    lastSpeechDraft = null;
    error = null;
    ocrWarning = null;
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
      pendingProcessing = false;
    });
  }

  Future<void> _scanOcr(
    OcrSource source, {
    bool sample = false,
    bool correction = false,
  }) async {
    if (scanning || listening || submitting) return;
    final before = text.value;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      scanning = true;
      error = null;
      ocrWarning = null;
      pendingProcessing = false;
    });
    final current = generation;
    final scanner = ref.read(scanJapaneseTextProvider);
    SignReading? sign;
    String? glyph;
    Uint8List? original;
    Future<Uint8List?> select(Uint8List bytes) async {
      if (!mounted || current != generation) return null;
      original = bytes;
      return Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
          builder: (_) => RegionScreen(
            bytes,
            sign: sign,
            scan: scanner,
            readGlyph: ref.read(readPrintedGlyphProvider),
            onGlyph: (ch) => glyph = ch,
            glyphOnly: correction,
          ),
        ),
      );
    }

    try {
      final OcrDraft? draft;
      if (correction) {
        final bytes = correctionImage;
        if (bytes == null) return;
        await select(bytes);
        draft = null;
      } else if (sample) {
        final index = await pickSign(context);
        if (index == null || !mounted || current != generation) return;
        if (index == -2) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const SignCheckScreen()),
          );
          return;
        }
        if (index >= 0) sign = streetSigns[index];
        final bytes = sign == null
            ? await sampleSign()
            : (await rootBundle.load(sign.asset)).buffer.asUint8List();
        final png = await select(bytes);
        if (!mounted || generation != current) return;
        draft = png == null ? null : await scanner.fromBytes(png);
      } else {
        final useRegion =
            scanner.supportsRegion && (source == OcrSource.camera || cropFirst);
        if (useRegion) {
          draft = await scanner(source, select: select);
        } else if (scanner.supportsRegion) {
          draft = await scanner(
            source,
            select: (bytes) async {
              original = bytes;
              return bytes;
            },
          );
        } else {
          draft = await scanner(source);
        }
      }
      if (!mounted || generation != current) return;
      if (glyph != null) {
        if (text.text != before.text) return;
        correctionImage = original;
        text.selection = before.selection;
        insert(glyph!);
        setState(() {
          lastOcrDraft = null;
          lastSign = null;
          ocrApplied = true;
          voiceApplied = false;
          lastSpeechDraft = null;
        });
        return;
      }
      if (draft == null) {
        return;
      }
      final recognized = draft.text;
      if (recognized.trim().isEmpty) {
        setState(() {
          ocrWarning =
              'Không nhận diện được chữ tiếng Nhật rõ ràng từ ảnh. Bạn có thể chụp lại nơi đủ sáng hoặc nhập tay.';
        });
        return;
      }
      setState(() {
        correctionImage = original;
        text.text = recognized;
        text.selection = TextSelection.collapsed(offset: text.text.length);
        ocrApplied = true;
        voiceApplied = false;
        lastOcrDraft = draft;
        lastSign = sign;
        lastSpeechDraft = null;
        _requestSession.reset();
      });
    } on OcrException catch (e) {
      if (mounted && current == generation) {
        setState(() {
          if (original != null) correctionImage = original;
          ocrWarning = e.message;
        });
      }
    } catch (_) {
      if (mounted && current == generation) {
        setState(
          () => ocrWarning =
              'Chưa thể đọc ảnh trên thiết bị lúc này. Bạn vẫn có thể nhập câu thủ công.',
        );
      }
    } finally {
      if (mounted && current == generation) setState(() => scanning = false);
    }
  }

  Future<void> _listenVoice() async {
    if (scanning || listening || submitting) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      listening = true;
      error = null;
      ocrWarning = null;
      pendingProcessing = false;
    });
    try {
      final draft = await ref.read(listenJapaneseSpeechProvider)();
      if (!mounted) return;
      if (draft == null) {
        return;
      }
      setState(() {
        correctionImage = null;
        text.text = draft.text;
        text.selection = TextSelection.collapsed(offset: text.text.length);
        voiceApplied = true;
        ocrApplied = false;
        lastSpeechDraft = draft;
        lastOcrDraft = null;
        _requestSession.reset();
      });
    } on SpeechException catch (e) {
      if (mounted) {
        setState(() => ocrWarning = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => ocrWarning =
              'Chưa thể nhận diện giọng nói lúc này. Bạn vẫn có thể nhập tay hoặc quét ảnh.',
        );
      }
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  Future<void> _analyzeAi() async {
    final useCase = ref.read(analyzeGrammarSentenceProvider);
    if (useCase == null || submitting || scanning) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      submitting = true;
      error = null;
      pendingProcessing = false;
    });
    try {
      final requestId = _requestSession.resolveIdForText(text.text, _uuid.v4);
      GrammarAnalysisResult result;
      try {
        result = await useCase(draftText: text.text, requestId: requestId);
      } on AnalysisException catch (e) {
        if (e.kind == AnalysisFailureKind.processing) {
          // Single bounded retry with the exact same idempotency request_id.
          await Future<void>.delayed(const Duration(milliseconds: 1400));
          if (!mounted) return;
          result = await useCase(draftText: text.text, requestId: requestId);
        } else {
          rethrow;
        }
      }
      if (!mounted) return;
      _requestSession.reset();
      ref.invalidate(analysisQuotaProvider);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SentenceResultScreen(analysis: result, sourceIsOcr: ocrApplied),
        ),
      );
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } on AnalysisException catch (e) {
      if (!mounted) return;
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
        pendingProcessing = e.kind == AnalysisFailureKind.processing;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Chưa hoàn tất phân tích câu. Bản nháp vẫn được giữ nguyên để bạn thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> previewLocal() async {
    if (submitting || scanning) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final result = await ref.read(previewSentenceProvider)(text.text);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SentenceResultScreen(result: result, sourceIsOcr: ocrApplied),
        ),
      );
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Chưa đọc được kho ví dụ. Bạn có thể thử lại.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  String _formatResetLocal(DateTime utc) {
    final local = utc.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm ngày ${local.day}/${local.month}';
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

    final colors = Theme.of(context).colorScheme;
    final tones = BunlyTones.of(context);
    final samples = catalog.hasValue && !catalog.hasError && !catalog.isLoading
        ? catalog.requireValue.points
              .expand((point) => point.examples)
              .map((example) => example.japanese)
              .toList()
        : const <String>[];
    final charCount = text.text.replaceAll('\r\n', '\n').trim().runes.length;
    final limit = isAiConnected ? analysisMaxCodepoints : previewMaxCodepoints;
    final busy = submitting || scanning || listening;

    final hasOcrResult = ocrApplied && ocrWarning == null;
    final captureSection = LearningSection(
      children: [
        if (hasOcrResult) ...[
          Text(
            'Quét ảnh khác',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colors.secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey('ocr-camera-button'),
              onPressed: busy ? null : () => _scanOcr(OcrSource.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: Text(hasOcrResult ? 'Chụp lại' : 'Chụp ảnh'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('ocr-gallery-button'),
              onPressed: busy ? null : () => _scanOcr(OcrSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: Text(hasOcrResult ? 'Chọn ảnh khác' : 'Chọn ảnh'),
            ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
              FilterChip(
                avatar: const Icon(Icons.crop, size: 18),
                label: const Text('Khoanh vùng'),
                selected: cropFirst,
                onSelected: busy ? null : (v) => setState(() => cropFirst = v),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => _scanOcr(OcrSource.gallery, sample: true),
                child: const Text('Thử ảnh mẫu'),
              ),
            ],
            if (ref.watch(localSpeechAvailableProvider))
              OutlinedButton.icon(
                key: const ValueKey('voice-input-button'),
                onPressed: busy ? null : _listenVoice,
                icon: const Icon(Icons.mic_outlined, size: 18),
                label: const Text('Giọng nói (Micro)'),
              ),
          ],
        ),
        if (scanning || listening) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(
            listening
                ? 'Đang lắng nghe giọng nói tiếng Nhật…'
                : 'Đang đọc chữ tiếng Nhật từ ảnh…',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
        if (cropFirst && !hasOcrResult) ...[
          const SizedBox(height: 8),
          Text(
            'Để sửa một chữ, chọn chữ sai trong câu rồi khoanh chữ trên ảnh.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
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
        if (voiceApplied && ocrWarning == null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tones.primaryFixed.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.record_voice_over_outlined,
                      size: 16,
                      color: tones.onPrimaryFixed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đã nghe câu tiếng Nhật — bạn có thể sửa hoặc chọn cách viết khác.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tones.onPrimaryFixed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (lastSpeechDraft != null) ...[
                  const SizedBox(height: 8),
                  _SpeechReviewSummary(
                    draft: lastSpeechDraft!,
                    currentText: text.text,
                    onSelectAlternative: busy
                        ? null
                        : (alt) => setState(() {
                            text.text = alt;
                            text.selection = TextSelection.collapsed(
                              offset: text.text.length,
                            );
                            error = null;
                            pendingProcessing = false;
                            _requestSession.reset();
                          }),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );

    final sentenceSection = LearningSection(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_note_outlined, size: 20, color: colors.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Câu tiếng Nhật của bạn',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isAiConnected
                    ? '$charCount / $limit ký tự AI'
                    : '$charCount / $limit ký tự',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: charCount > limit ? colors.error : colors.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (hasOcrResult) ...[
          const SizedBox(height: 10),
          if (lastOcrDraft != null)
            _OcrReviewSummary(
              draft: lastOcrDraft!,
              thumbnail: correctionImage,
              currentText: text.text,
              onRepair: busy || correctionImage == null
                  ? null
                  : () => _scanOcr(OcrSource.gallery, correction: true),
              onSelectSentence: busy
                  ? null
                  : (sentence) => setState(() {
                      text.text = sentence;
                      text.selection = TextSelection.collapsed(
                        offset: text.text.length,
                      );
                      error = null;
                      pendingProcessing = false;
                      _requestSession.reset();
                    }),
            )
          else
            Container(
              key: const ValueKey('ocr-review-summary'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: tones.primaryFixed.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: tones.onPrimaryFixed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đã cập nhật chữ từ ảnh vừa quét.',
                      key: const ValueKey('ocr-ready-banner'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tones.onPrimaryFixed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (lastSign != null && lastOcrDraft != null) ...[
            const SizedBox(height: 6),
            SignComparison(lastSign!, lastOcrDraft!.text),
          ],
        ],
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('sentence-input'),
          controller: text,
          focusNode: focus,
          enabled: !busy,
          minLines: 3,
          maxLines: 7,
          maxLength: previewMaxCodepoints,
          buildCounter:
              (
                _, {
                required currentLength,
                required isFocused,
                required maxLength,
              }) => null,
          style: const TextStyle(fontSize: 22, height: 1.7),
          decoration: const InputDecoration(
            hintText: 'Nhập hoặc dán câu tiếng Nhật…',
          ),
          onChanged: (_) => setState(() {
            error = null;
            pendingProcessing = false;
          }),
        ),
        if (correctionImage != null) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('ocr-repair'),
                onPressed: busy
                    ? null
                    : () => _scanOcr(OcrSource.gallery, correction: true),
                icon: const Icon(Icons.crop_free, size: 18),
                label: const Text('Sửa 1 chữ từ ảnh'),
              ),
              if (hasOcrResult)
                TextButton.icon(
                  onPressed: busy ? null : () => _scanOcr(OcrSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Chụp lại'),
                ),
            ],
          ),
        ],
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
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                onPressed: busy ? null : () => insert(char),
                child: Text(
                  char,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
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
                        pendingProcessing = false;
                      }),
                icon: const Icon(Icons.undo, size: 16),
                label: const Text('Khôi phục câu ban đầu'),
              ),
            if (text.text.isNotEmpty ||
                lastOcrDraft != null ||
                lastSpeechDraft != null)
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        setState(() {
                          text.clear();
                          lastSpeechDraft = null;
                          voiceApplied = false;
                          correctionImage = null;
                          ocrApplied = false;
                          lastOcrDraft = null;
                          lastSign = null;
                          error = null;
                          ocrWarning = null;
                          pendingProcessing = false;
                          _requestSession.reset();
                        });
                        focus.requestFocus();
                      },
                icon: const Icon(Icons.keyboard_outlined, size: 16),
                label: const Text('Xóa câu'),
              ),
          ],
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Xác nhận câu tiếng Nhật')),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            top: BorderSide(color: tones.subtleBorder.withValues(alpha: 0.35)),
          ),
        ),
        child: SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (error != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          error!,
                          style: TextStyle(color: colors.onErrorContainer),
                        ),
                      ),
                    FilledButton.icon(
                      key: const ValueKey('sentence-primary-cta'),
                      onPressed: busy
                          ? null
                          : isAiConnected
                          ? _analyzeAi
                          : previewLocal,
                      icon: submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              isAiConnected
                                  ? Icons.auto_awesome
                                  : Icons.arrow_forward,
                            ),
                      label: Text(
                        submitting
                            ? (isAiConnected ? 'Đang phân tích…' : 'Đang mở…')
                            : isAiConnected
                            ? (pendingProcessing
                                  ? 'Kiểm tra lại kết quả AI'
                                  : 'Phân tích ngữ pháp AI')
                            : 'Xem ngữ pháp trong câu',
                      ),
                    ),
                    if (isAiConnected) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        key: const ValueKey('sentence-offline-ai-cta'),
                        onPressed: busy ? null : previewLocal,
                        icon: const Icon(Icons.find_in_page_outlined, size: 18),
                        label: const Text('Xem nhanh trên máy'),
                      ),
                    ],
                  ],
                ),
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
            children: [
              if (isAiConnected)
                const LearningNotice(
                  title: 'Phân tích AI',
                  icon: Icons.shield_outlined,
                  message:
                      'Ảnh ở lại trên máy. Chỉ câu bạn xác nhận mới được gửi để phân tích.',
                )
              else
                Row(
                  children: [
                    Icon(
                      Icons.offline_pin_outlined,
                      color: colors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Ảnh và câu được xử lý trực tiếp trên máy.'),
                    ),
                  ],
                ),
              if (isAiConnected)
                _QuotaBanner(
                  quota: quota,
                  formatReset: _formatResetLocal,
                  onRetry: () => ref.invalidate(analysisQuotaProvider),
                ),
              const SizedBox(height: 14),
              if (hasOcrResult) ...[
                sentenceSection,
                const SizedBox(height: 16),
                captureSection,
              ] else ...[
                captureSection,
                const SizedBox(height: 16),
                sentenceSection,
              ],
              const SizedBox(height: 16),
              LearningSection(
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_stories, size: 18, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Thử với câu trong kho',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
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
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Text(
                              sample,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: Icon(
                              Icons.north_west,
                              size: 18,
                              color: colors.primary,
                            ),
                            onTap: busy
                                ? null
                                : () => setState(() {
                                    text.text = sample;
                                    text.selection = TextSelection.collapsed(
                                      offset: text.text.length,
                                    );
                                    correctionImage = null;
                                    ocrApplied = false;
                                    lastOcrDraft = null;
                                    error = null;
                                    ocrWarning = null;
                                    pendingProcessing = false;
                                  }),
                          ),
                        ),
                      ),
                ],
              ),
              const SizedBox(height: 16),
              if (isAiConnected)
                LearningNotice(
                  title: 'Bạn quyết định dữ liệu được gửi',
                  icon: Icons.verified_user_outlined,
                  message:
                      'Chỉ gửi câu đã sửa khi bạn chọn “Phân tích ngữ pháp AI”. Bạn có thể lưu câu vào Sổ học sau khi xem kết quả.',
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _OcrReviewSummary extends StatelessWidget {
  const _OcrReviewSummary({
    required this.draft,
    required this.thumbnail,
    required this.currentText,
    required this.onRepair,
    required this.onSelectSentence,
  });

  final OcrDraft draft;
  final Uint8List? thumbnail;
  final String currentText;
  final VoidCallback? onRepair;
  final ValueChanged<String>? onSelectSentence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tones = BunlyTones.of(context);
    final tier = draft.confidenceTier;
    final lowLines = draft.lowConfidenceLines;
    final needsCheck =
        tier == OcrConfidenceTier.low ||
        tier == OcrConfidenceTier.medium ||
        lowLines.isNotEmpty;

    final bg = needsCheck
        ? colors.tertiaryContainer
        : tones.primaryFixed.withValues(alpha: 0.45);
    final fg = needsCheck ? colors.onTertiaryContainer : tones.onPrimaryFixed;
    final icon = needsCheck
        ? Icons.tips_and_updates_outlined
        : Icons.check_circle_outline;

    return Container(
      key: const ValueKey('ocr-review-summary'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (thumbnail != null) ...[
                Semantics(
                  button: onRepair != null,
                  label: 'Xem ảnh vừa quét để sửa chữ',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Material(
                      color: colors.surfaceContainerHigh,
                      child: InkWell(
                        onTap: onRepair,
                        child: Image.memory(
                          thumbnail!,
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => SizedBox(
                            width: 52,
                            height: 52,
                            child: Icon(
                              Icons.image_outlined,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ] else ...[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      needsCheck
                          ? 'Một vài chữ hơi mờ — hãy kiểm tra lại nhé'
                          : 'Đã đọc chữ từ ảnh — xem lướt lại trước khi phân tích',
                      key: ValueKey(
                        needsCheck
                            ? 'ocr-low-confidence-warning'
                            : 'ocr-ready-banner',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (needsCheck && lowLines.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      for (final line in lowLines)
                        Text(
                          'Nên xem lại: 「${line.text}」',
                          style: theme.textTheme.bodySmall?.copyWith(color: fg),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (draft.candidateSentences.length > 1) ...[
            const SizedBox(height: 10),
            Text(
              'Ảnh có nhiều câu — chạm để chọn 1 câu muốn học:',
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sentence in draft.candidateSentences)
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      sentence,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: currentText.trim() == sentence.trim(),
                    onSelected: onSelectSentence == null
                        ? null
                        : (_) => onSelectSentence!(sentence),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SpeechReviewSummary extends StatelessWidget {
  const _SpeechReviewSummary({
    required this.draft,
    required this.currentText,
    required this.onSelectAlternative,
  });

  final SpeechDraft draft;
  final String currentText;
  final ValueChanged<String>? onSelectAlternative;

  @override
  Widget build(BuildContext context) {
    if (draft.alternatives.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cách viết khác (chạm để chọn):',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final alt in draft.alternatives)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  alt,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                selected: currentText.trim() == alt.trim(),
                onSelected: onSelectAlternative == null
                    ? null
                    : (_) => onSelectAlternative!(alt),
              ),
          ],
        ),
      ],
    );
  }
}

class _QuotaBanner extends StatelessWidget {
  const _QuotaBanner({
    required this.quota,
    required this.formatReset,
    required this.onRetry,
  });

  final AsyncValue<AnalysisQuotaStatus?> quota;
  final String Function(DateTime) formatReset;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (quota is AsyncData<AnalysisQuotaStatus?> && quota.valueOrNull == null) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: quota.when(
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
                'Đang kiểm tra lượt phân tích AI hôm nay…',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        error: (_, _) => Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: colors.secondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Chưa đọc được số lượt AI lúc này.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
        data: (status) {
          if (status == null) return const SizedBox.shrink();
          final canAnalyze = status.hasEntitlement && status.remainingQuota > 0;
          final resetText = ' · Làm mới lúc ${formatReset(status.resetAtUtc)}';
          final text = !status.hasEntitlement
              ? 'Tài khoản chưa có lượt phân tích AI hôm nay.$resetText'
              : 'Hôm nay còn ${status.remainingQuota}/${status.dailyLimit} lượt phân tích AI$resetText';
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                canAnalyze ? Icons.bolt_outlined : Icons.block_outlined,
                size: 16,
                color: canAnalyze ? colors.primary : colors.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
