import 'town_stop.dart';

extension WorldChoices on TownStop {
  List<String> get choices {
    final pair = switch (this) {
      TownStop.breakfast => ('朝ご飯が好きです。', '晩ご飯を作ります。'),
      TownStop.supper => ('夕食の前に寝ます。', '朝ご飯を食べます。'),
      TownStop.study => ('昨日、日本語を勉強しました。', '毎日、英語を教えます。'),
      TownStop.ramen => ('うどんを食べました。', 'お茶を飲みたいです。'),
      TownStop.station => ('京都から来ました。', '切符を買いたいです。'),
      TownStop.shop => ('本を読みたいです。', '本を買いました。'),
      TownStop.home => ('ご飯を食べてから手を洗います。', '食事の後で寝ます。'),
      TownStop.plaza => ('昨日は休みました。', 'もう少し走りましょう。'),
      TownStop.library => ('パソコンを買いたいです。', 'パソコンを使っています。'),
      TownStop.haru => ('うどんを食べたいです。', 'うどんを食べました。'),
      TownStop.ren => ('先週、映画を見ました。', '週末は忙しかったです。'),
      TownStop.jun => ('この本を貸してください。', 'この本を読みました。'),
      TownStop.mio => ('これは何ですか。', 'これは誰のですか。'),
      TownStop.toma => ('新幹線に乗りたいです。', '明日、新幹線に乗ります。'),
      TownStop.sweets => ('夜はケーキを食べてもいいです。', '夜は甘いものを食べましょう。'),
      TownStop.festival => ('秋になると葉が落ちます。', '冬になると雪が降ります。'),
      TownStop.shrine => ('写真を撮ってもいいです。', '写真を撮りましょう。'),
    };
    return [prompt.example, pair.$1, pair.$2];
  }

  List<String> get lines => [greeting, ...choices, reply];
  String clip(String line) {
    final index = lines.indexOf(line);
    if (index < 0) throw ArgumentError('Unknown World line');
    return 'bunly_world_${name}_$index';
  }
}
