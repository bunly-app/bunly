import '../../grammar/domain/grammar_point.dart';
import 'on_device_grammar_detector.dart';

export 'on_device_grammar_detector.dart';

class SentencePreview {
  const SentencePreview({
    required this.text,
    required this.matches,
    this.onDeviceMatches = const [],
    this.latencyMs,
  });

  final String text;
  final List<GrammarPoint> matches;
  final List<OnDeviceGrammarMatch> onDeviceMatches;
  final int? latencyMs;
}

abstract interface class SentencePreviewRepository {
  Future<SentencePreview> preview(String confirmedText);
}

const previewMaxCodepoints = 2000;

class PreviewSentence {
  const PreviewSentence(this.repository);
  final SentencePreviewRepository repository;

  Future<SentencePreview> call(String draft) {
    final text = draft.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty || text.runes.length > previewMaxCodepoints) {
      throw const FormatException(
        'Nhập câu từ 1 đến $previewMaxCodepoints ký tự.',
      );
    }
    return repository.preview(text);
  }
}
