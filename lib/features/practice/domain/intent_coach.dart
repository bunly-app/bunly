import 'dart:math';

enum Intent { permission, request }

/// Only these bundled examples can be scored. The free-text editor and
/// handoff protocol never supply input to this classifier.
enum IntentPair {
  photo('写真を撮って', 'もいいですか', 'ください'),
  window('窓を開けて', 'もいいですか', 'くれますか'),
  light('電気を消して', 'もいいですか', 'もらえますか'),
  book('この本を読んで', 'もよろしいですか', 'いただけますか'),
  chair('椅子を運んで', 'いいですか', 'ください'),
  music('音楽をかけて', 'もいいですか', 'いただけますか'),
  // Added after selecting the prototypes and rejection thresholds.
  ticket('切符を買って', 'もよろしいですか', 'いただけますか'),
  cup('コップを洗って', 'いいですか', 'くれますか'),
  luggage('スーツケースを運んで', 'もいいですか', 'もらえますか'),
  print('資料を印刷して', 'もいいですか', 'ください');

  const IntentPair(this.stem, this.first, this.second);
  final String stem, first, second;

  String sentence(int choice) => '$stem${[first, second][choice]}。';
}

typedef Prediction = Intent? Function(IntentPair pair, int choice);

/// Classify before checking the authored key. Predictions never change
/// assessment, review scheduling or the saved lesson.
class IntentCoach {
  const IntentCoach(this.predict);
  final Prediction predict;

  ({Intent intent, bool fromModel}) explain(IntentPair pair, int choice) {
    Intent? result;
    try {
      result = predict(pair, choice);
    } on Exception {
      // A failed local experiment must leave the lesson usable.
    }
    final key = const [Intent.permission, Intent.request][choice];
    if (result != null && result == key) {
      return (intent: result, fromModel: true);
    }
    return (intent: key, fromModel: false);
  }
}

/// Cosine nearest-centroid classifier trained once on paired examples.
/// Matching stems within each pair balance the verbs across both classes.
class LocalIntentModel {
  static const version = 'bunly-intent-centroid-v1';
  static const training = [
    ('ここに座ってもいいですか', 'ここに座ってください'),
    ('名前を書いてもいいですか', '名前を書いてくれますか'),
    ('先に帰っていいですか', '先に帰ってください'),
    ('ドアを閉めてもよろしいですか', 'ドアを閉めていただけますか'),
    ('これを見てもいいですか', 'これを見てもらえますか'),
    ('ここで待ってもいいですか', 'ここで待ってくれますか'),
    ('中に入ってもよろしいですか', '中に入ってください'),
    ('地図を見せてもいいですか', '地図を見せていただけますか'),
    ('水を飲んでいいですか', '水を飲んでください'),
    ('荷物を持ってもいいですか', '荷物を持ってもらえますか'),
    ('先生を呼んでもいいですか', '先生を呼んでくれますか'),
    ('道を選んでもよろしいですか', '道を選んでいただけますか'),
    ('ペンを借りてもいいですか', 'ペンを借りてください'),
    ('先に行っていいですか', '先に行ってもらえますか'),
    ('ここで休んでもいいですか', 'ここで休んでください'),
    ('住所を確認してもよろしいですか', '住所を確認していただけますか'),
  ];

  static const otherExamples = [
    '元気ですか',
    '今何時ですか',
    'これは何ですか',
    '今日は暑いです',
    '日本語が好きです',
    'どの駅ですか',
    'あの人は誰ですか',
    'おいしいです',
    '日曜日は休みです',
    '映画を見ました',
    '昨日は雨でした',
    '明日も学校ですか',
    '赤い花が咲いています',
    '一緒に行きませんか',
    '本を買います',
    'おはようございます',
  ];

  // Both types can end in もいいですか, just like the target class.
  // Use separate prototypes so that the rare patterns are not diluted.
  static const contrasts = [
    '水を飲むもいいですか',
    '名前を書くもいいですか',
    '先生を呼ぶもいいですか',
    'ここに座るもいいですか',
    '荷物を持つもいいですか',
    '先に帰るもいいですか',
    '地図を見せるもいいですか',
    '先に行くもいいですか',
    '水を飲まなくてもいいですか',
    '名前を書かなくてもいいですか',
    '先生を呼ばなくてもいいですか',
    'ここに座らなくてもいいですか',
    '荷物を持たなくてもいいですか',
    '先に帰らなくてもいいですか',
    '地図を見せなくてもいいですか',
    '先に行かなくてもいいですか',
  ];

  static Map<String, double> _unit(Map<String, double> vector) {
    final length = sqrt(vector.values.fold<double>(0, (s, x) => s + x * x));
    return vector.map((k, v) => MapEntry(k, v / length));
  }

  static Map<String, double> _features(String sentence) {
    final chars = sentence.replaceAll('。', '').runes.toList();
    final grams = <String, double>{};
    for (var size = 2; size <= 4; size++) {
      for (var i = 0; i + size <= chars.length; i++) {
        final gram = String.fromCharCodes(chars, i, i + size);
        grams[gram] = (grams[gram] ?? 0) + 1;
      }
    }
    return _unit(grams);
  }

  static Map<String, double> _centroid(Iterable<String> examples) {
    final sum = <String, double>{};
    for (final sentence in examples) {
      _features(sentence).forEach((key, value) {
        sum[key] = (sum[key] ?? 0) + value;
      });
    }
    return _unit(sum);
  }

  final _malformed = _centroid(contrasts.take(8));
  final _negative = _centroid(contrasts.skip(8));
  final _other = _centroid(otherExamples);
  final _permission = [
    for (final ending in ['もいいですか', 'よろしいですか', 'ていいですか', 'でいいですか'])
      _centroid(
        training.map((p) => p.$1).where((text) => text.endsWith(ending)),
      ),
  ];
  final _request = _centroid(training.map((p) => p.$2));

  Intent? predict(IntentPair pair, int choice) =>
      _classify(pair.sentence(choice));

  Intent? _classify(String sentence) {
    final vector = _features(sentence);
    double similarity(Map<String, double> center) =>
        vector.entries.fold(0.0, (s, e) => s + e.value * (center[e.key] ?? 0));
    final a = _permission.map(similarity).reduce(max);
    final b = similarity(_request);
    final competitor = [
      min(a, b),
      similarity(_other),
      similarity(_malformed),
      similarity(_negative),
    ].reduce(max);
    if (max(a, b) < 0.15 || max(a, b) - competitor < 0.05) return null;
    return a > b ? Intent.permission : Intent.request;
  }

  // Negative controls for the experiment, never displayed as lesson content.
  List<Intent?> checkControls() => [
    for (final phrase in const [
      '冷たいです。',
      'こんにちは。',
      '駅はどこですか。',
      '昨日、本を買いました。',
      '写真を撮るもいいですか。',
      '写真を撮らなくてもいいですか。',
      'この席は空いていますか。',
      '窓を開けましょうか。',
      '切符を買わなくてもいいですか。',
      '資料を印刷するもいいですか。',
      '窓を開けてはいけません。',
      'この本を読んでいますか。',
    ])
      _classify(phrase),
  ];
}
