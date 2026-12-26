import 'grammar_point.dart';

// Additional on-device examples. Keep the synced catalog and its IDs intact.
const _extra = <String, List<GrammarExample>>{
  '〜たことがある': [
    GrammarExample('京都で着物を着たことがあります。', 'Tôi từng mặc kimono ở Kyoto.'),
    GrammarExample('納豆を食べたことがありますか。', 'Bạn đã từng ăn natto chưa?'),
  ],
  '〜たい': [
    GrammarExample('海の近くに住みたいです。', 'Tôi muốn sống gần biển.'),
    GrammarExample('週末は何をしたいですか。', 'Cuối tuần bạn muốn làm gì?'),
  ],
  '〜ている': [
    GrammarExample('駅で友達を待っています。', 'Tôi đang đợi bạn ở ga.'),
    GrammarExample('妹は今、ピアノを弾いています。', 'Em gái tôi đang chơi piano.'),
  ],
  '〜てもいい': [
    GrammarExample('窓を開けてもいいですか。', 'Tôi mở cửa sổ được không?'),
    GrammarExample('フラッシュを使ってもいいですか。', 'Tôi dùng đèn flash được không?'),
  ],
  '〜てはいけない': [
    GrammarExample('この川で泳いではいけません。', 'Không được bơi ở con sông này.'),
    GrammarExample('ここに自転車を置いてはいけません。', 'Không được để xe đạp ở đây.'),
  ],
  '〜なければならない': [
    GrammarExample('明日は早く起きなければなりません。', 'Ngày mai tôi phải dậy sớm.'),
    GrammarExample('切符を買わなければなりません。', 'Tôi phải mua vé.'),
  ],
  '〜なくてもいい': [
    GrammarExample('靴を脱がなくてもいいです。', 'Bạn không cần cởi giày.'),
    GrammarExample('全部覚えなくてもいいですよ。', 'Bạn không cần nhớ hết đâu.'),
  ],
  '〜つもりだ': [
    GrammarExample('夏休みに北海道へ行くつもりです。', 'Tôi định đến Hokkaido vào kỳ nghỉ hè.'),
    GrammarExample('今日は出かけないつもりです。', 'Hôm nay tôi định không ra ngoài.'),
  ],
  '〜ながら': [
    GrammarExample('歩きながら電話をしないでください。', 'Đừng vừa đi bộ vừa gọi điện.'),
    GrammarExample('お茶を飲みながら話しましょう。', 'Cùng vừa uống trà vừa trò chuyện nhé.'),
  ],
  '〜より〜のほうが': [
    GrammarExample('大阪より京都のほうが静かです。', 'Kyoto yên tĩnh hơn Osaka.'),
    GrammarExample('冬より春のほうが好きです。', 'Tôi thích mùa xuân hơn mùa đông.'),
  ],
  '〜ことができる': [
    GrammarExample('ここで切符を買うことができます。', 'Có thể mua vé tại đây.'),
    GrammarExample('この図書館で映画を見ることができます。', 'Ở thư viện này có thể xem phim.'),
  ],
  '〜てから': [
    GrammarExample('駅に着いてから電話します。', 'Đến ga rồi tôi sẽ gọi.'),
    GrammarExample('宿題をしてから遊びます。', 'Làm bài tập xong tôi mới đi chơi.'),
  ],
};

List<GrammarExample> studyExamples(GrammarPoint point) {
  final seen = <String>{};
  return [
    for (final e in [...point.examples, ...?_extra[point.pattern]])
      if (seen.add(e.japanese)) e,
  ];
}
