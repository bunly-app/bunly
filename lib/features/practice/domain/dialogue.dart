import 'scene_session.dart';

abstract interface class OfflineMicrophone {
  Future<bool> installed(String locale);
  Future<String?> listen(String locale);
  Future<void> cancel();
}

abstract interface class SampleRecognizer {
  Future<String?> recognizeSample();
}

abstract interface class TurnControl {
  Future<void> stopTurn();
  Future<void> releaseModel();
}

enum MicrophoneAccess { ready, granted, denied, unavailable }

abstract interface class MicrophonePermission {
  Future<MicrophoneAccess> checkJapanesePermission();
}

class SpeakTurn {
  Future<MicrophoneAccess> checkAccess() async {
    if (mic case final MicrophonePermission control) {
      return control.checkJapanesePermission();
    }
    return MicrophoneAccess.ready;
  }

  Future<void> stop() async {
    if (mic case final TurnControl control) {
      await control.stopTurn();
    }
  }

  Future<void> release() async {
    if (mic case final TurnControl control) {
      await control.releaseModel();
    }
  }

  Future<String?> sample() async {
    if (mic case final SampleRecognizer detector) {
      return detector.recognizeSample();
    }
    return null;
  }

  const SpeakTurn(this.mic);
  final OfflineMicrophone mic;
  Future<bool> enabled(bool vietnamese) =>
      mic.installed(vietnamese ? 'vi-VN' : 'ja-JP');
  Future<String?> call(bool vietnamese) =>
      mic.listen(vietnamese ? 'vi-VN' : 'ja-JP');
  Future<void> cancel() => mic.cancel();
}

class Exchange {
  const Exchange(
    this.prompt,
    this.subtitle,
    this.goal,
    this.pieces,
    this.clue,
    this.tip, {
    this.turn,
    this.variants = const [],
  });
  final String prompt, subtitle, goal, clue, tip;
  final List<String> pieces, variants;
  final SceneTurn? turn;
  String get sample => '${pieces.join()}。';
  String? check(String text) {
    if (turn != null) {
      final verdict = turn!.judge(text);
      return verdict == SceneIssue.none ? null : verdict.advice;
    }
    String clean(String s) => s.replaceAll(RegExp(r'[！？。?!、,.\s　]'), '');
    final s = clean(text);
    if ([sample, ...variants].any((a) => s == clean(a))) return null;
    if (s.isEmpty) return 'Hãy thử ghép một câu trước.';
    for (final piece in pieces) {
      if (!s.contains(clean(piece))) return tip;
    }
    return 'Câu này khác mẫu đang luyện. Hãy đối chiếu thứ tự các cụm từ.';
  }

  String coach(String vietnamese) {
    final words = vietnamese
        .toLowerCase()
        .replaceAll(RegExp(r'[.,?!]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return RegExp(clue).hasMatch(words)
        ? tip
        : 'Hãy thử diễn đạt ý “$goal” hoặc mở câu mẫu.';
  }
}

enum Dialogue {
  trip(
    'Đi Phú Sĩ',
    [
      Exchange(
        'どこへ行きますか。',
        'Bạn đi đâu thế?',
        'Tôi đi đến núi Phú Sĩ.',
        ['富士山', 'へ', '行きます'],
        'phú sĩ|fuji',
        'Đặt へ sau điểm đến 富士山.',
        variants: ['富士山に行きます', '富士山へいきます'],
      ),
      Exchange(
        'いいですね。どうやって行きますか。',
        'Hay quá. Bạn đi bằng gì?',
        'Tôi đi bằng tàu điện.',
        ['電車', 'で', '行きます'],
        'tàu|xe điện',
        'Dùng で sau phương tiện 電車.',
        variants: ['電車でいきます'],
      ),
      Exchange(
        '切符はもう買いましたか。',
        'Bạn mua vé chưa?',
        'Chưa, tôi vẫn chưa mua.',
        ['いいえ、', 'まだ', 'です'],
        'chưa',
        'まだです diễn tả việc vẫn chưa làm.',
        variants: ['まだです', 'いいえまだ買っていません'],
      ),
    ],
    'じゃあ、一緒に買いましょう。',
    'Vậy mình cùng mua nhé.',
  ),
  cinema(
    'Hẹn xem phim',
    [
      Exchange(
        '週末は何をしたいですか。',
        'Cuối tuần bạn muốn làm gì?',
        'Tôi muốn xem phim.',
        ['映画', 'を', '見たい', 'です'],
        'phim',
        'Đổi 見ます thành 見たいです để bày tỏ mong muốn.',
        variants: ['映画が見たいです', '映画をみたいです'],
      ),
      Exchange(
        '何曜日がいいですか。',
        'Bạn thích ngày nào trong tuần?',
        'Thứ Bảy thì tốt.',
        ['土曜日', 'が', 'いいです'],
        'thứ (bảy|7)|thứ bẩy',
        'Dùng が trước いいです để nêu lựa chọn.',
        variants: ['土曜がいいです', '土曜日が良いです'],
      ),
      Exchange(
        'どんな映画が好きですか。',
        'Bạn thích thể loại phim nào?',
        'Tôi thích anime.',
        ['アニメ', 'が', '好きです'],
        'hoạt hình|anime',
        'Với 好きです, đánh dấu thứ mình thích bằng が.',
        variants: ['アニメがすきです', '私はアニメが好きです'],
      ),
    ],
    '私もアニメが好きです。',
    'Tôi cũng thích anime.',
  ),
  museum(
    'Ở bảo tàng',
    [
      Exchange(
        '何かご質問はありますか。',
        'Bạn có câu hỏi nào không?',
        'Tôi chụp ảnh được không?',
        ['写真', 'を', '撮って', 'もいいですか'],
        'chụp|ảnh',
        '撮ってもいいですか dùng để xin phép tự chụp.',
        turn: SceneTurn.photo,
      ),
      Exchange(
        'ほかに質問はありますか。',
        'Bạn còn câu hỏi nào khác không?',
        'Tôi dùng đèn flash được không?',
        ['フラッシュ', 'を', '使って', 'もいいですか'],
        'đèn|flash',
        'Dùng 使って rồi thêm もいいですか.',
        turn: SceneTurn.flash,
      ),
    ],
    'すみません、フラッシュは使えません。',
    'Xin lỗi, bạn không thể dùng đèn flash được.',
  );

  const Dialogue(this.title, this.turns, this.ending, this.translation);
  final String title, ending, translation;
  final List<Exchange> turns;
}
