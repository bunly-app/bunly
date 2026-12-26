/// Only activate content for its original, reviewed catalog identity.
const taiId = '10000000-0000-0000-0000-000000000002';

enum TutorStage {
  weekend('Cuối tuần', 'Cuối tuần bạn muốn làm gì?', '映画を見たいです。'),
  cafe('Ở quán ăn', 'Bạn muốn ăn món gì ở đây?', 'うどんを食べたいです。'),
  station('Tại nhà ga', 'Bạn muốn đi đâu?', '京都へ行きたいです。'),
  shop('Cửa hàng', 'Bạn muốn mua gì?', '本を買いたいです。'),
  complete('Đã vận dụng', 'Bạn đã tự đặt câu với 〜たい.', '');

  const TutorStage(this.place, this.prompt, this.example);
  final String place, prompt, example;

  TutorStage get afterHelp => switch (this) {
    weekend || shop => cafe,
    cafe => station,
    station => shop,
    complete => complete,
  };
}

enum TutorResult {
  correct('Đúng rồi! Bạn đã diễn đạt được điều mình muốn.'),
  ending('Bỏ ます trước khi thêm たい. Ví dụ, 見ます → 見たいです。'),
  missing('Bạn đã nói về một hành động. Thử dùng 〜たい để nói điều bạn muốn.'),
  different('Bạn đã dùng 〜たい. Thử trả lời đúng tình huống bên trên.'),
  clarify('Câu này chưa rõ ý. Hãy thêm một hoạt động hoặc đối tượng cụ thể.'),
  negativeWish(
    '〜たくない diễn tả điều bạn không muốn làm. Đề này hỏi bạn muốn làm gì.',
  ),
  permissionInsteadOfBan(
    '〜てもいい cho phép làm việc đó. Đề này yêu cầu nói điều bị cấm.',
  ),
  banInsteadOfPermission(
    '〜てはいけない diễn tả điều bị cấm. Hãy đặt câu hỏi xin phép.',
  ),
  obligationInsteadOfChoice(
    '〜なければならない diễn tả nghĩa vụ. Đề này nói việc đó không bắt buộc.',
  ),
  choiceInsteadOfObligation(
    '〜なくてもいい nghĩa là không cần làm. Đề này yêu cầu nói việc bắt buộc.',
  ),
  unknown('Mình chưa kiểm tra được cách nói này. Thử một câu ngắn hơn nhé.');

  const TutorResult(this.message);
  final String message;
}

/// Conservative coverage: never grade an arbitrary sentence by its suffix alone.
class CheckTai {
  const CheckTai();
  static final _prefix = RegExp(r'^(?:私|わたし|僕|ぼく)は');
  static final _time = RegExp(r'^(?:今度の週末|週末|土曜日|日曜日|今日|明日|ここで)(?:は|に)?');
  static final _form = RegExp(r'^(.*?)(たい(?:です)?|たくない(?:です)?|たくありません|ます)$');
  static final _activities = <TutorStage, RegExp>{
    TutorStage.cafe: RegExp(
      r'^(?:ラーメン|らーめん|うどん|そば|そばめし|たこ焼き|たこやき|寿司|お寿司|すし|おすし|スシ|カレー|カレーライス|ご飯|ごはん|ピザ|パン|ケーキ|アイス|魚|さかな|肉|焼肉|天ぷら|てんぷら|パスタ|おにぎり|ハンバーガー|刺身|納豆|なっとう|オムライス|牛丼|りんご|リンゴ|チョコレート)(?:を|が)(?:食べ|たべ)$',
    ),
    TutorStage.station: RegExp(
      r'^(?:京都|きょうと|東京|とうきょう|大阪|おおさか|富士山|ふじさん|日本|にほん|奈良|学校|海|うみ|駅|えき|公園|こうえん|図書館|映画館|えいがかん|家|うち|北海道|沖縄|カフェ|博物館|デパート|ベトナム)(?:へ|に)(?:行き|いき)$',
    ),
    TutorStage.shop: RegExp(
      r'^(?:本|ほん|服|ふく|靴|くつ|かばん|カバン|バッグ|切符|きっぷ|漫画|マンガ|お土産|おみやげ|カメラ|パン|りんご|ケーキ|時計|帽子|シャツ|ペン|ノート|お茶|水)(?:を|が)(?:買い|かい)$',
    ),
    TutorStage.weekend: RegExp(
      r'^(?:(?:映画|えいが|テレビ|アニメ|ドラマ)(?:を|が)(?:見|み)|(?:本|ほん|漫画|マンガ)(?:を|が)(?:読み|よみ)|(?:友達|友だち|ともだち|家族|彼女|彼)に(?:会い|あい)|(?:友達と|ともだちと)?(?:遊び|あそび)|(?:音楽|おんがく)(?:を|が)(?:聞き|きき)|(?:日本語を|にほんごを)?(?:勉強|べんきょう)し|(?:サッカー|テニス|ゲーム)をし|(?:旅行|りょこう)し|寝|ね|休み|やすみ|泳ぎ|およぎ|(?:家で|うちで)?ゆっくりし|(?:コーヒー|お茶|水)(?:を|が)(?:飲み|のみ))$',
    ),
  };
  TutorResult call(TutorStage stage, String raw) {
    final s = raw
        .replaceAll(RegExp(r'[\s　]'), '')
        .replaceFirst(RegExp(r'[。.!！]+$'), '')
        .replaceFirst(_prefix, '')
        .replaceFirst(_time, '');
    if (stage == TutorStage.complete || s.isEmpty) return TutorResult.unknown;
    if (RegExp(r'ますたい(?:です)?$').hasMatch(s)) return TutorResult.ending;
    if (RegExp(r'^(?:食べ|たべ|行き|いき|買い|かい|見|み)たい(?:です)?$').hasMatch(s)) {
      return TutorResult.clarify;
    }
    final match = _form.firstMatch(s);
    if (match == null) return TutorResult.unknown;
    for (final entry in _activities.entries) {
      if (!entry.value.hasMatch(match[1]!)) continue;
      if (match[2]!.startsWith('たく')) return TutorResult.negativeWish;
      if (match[2] == 'ます') return TutorResult.missing;
      return stage == TutorStage.weekend || stage == entry.key
          ? TutorResult.correct
          : TutorResult.different;
    }
    return TutorResult.unknown;
  }
}

typedef TutorCheckpoint = ({TutorStage stage, bool assisted});

abstract interface class TutorStore {
  Future<Map<String, TutorCheckpoint>> readAll();
  Future<void> save(String id, TutorCheckpoint point);
}

class TutorLesson {
  const TutorLesson(this.store);
  final TutorStore store;
  Future<Map<String, TutorCheckpoint>> progress() => store.readAll();
  Future<TutorStage?> resume([String id = taiId]) async =>
      (await progress())[id]?.stage;
  Future<void> markHelp(String id, TutorStage stage) =>
      store.save(id, (stage: stage, assisted: true));

  Future<TutorStage> advance(
    TutorStage stage, {
    required bool assisted,
    String id = taiId,
  }) async {
    final previous = (await progress())[id];
    if (previous?.stage == TutorStage.complete) return TutorStage.complete;
    final helped =
        assisted || (previous?.stage == stage && previous?.assisted == true);
    final next = helped || stage == TutorStage.weekend
        ? stage.afterHelp
        : TutorStage.complete;
    await store.save(id, (stage: next, assisted: false));
    return next;
  }
}
