import '../../practice/domain/tutor.dart';
import '../../practice/domain/tutor_units.dart';

enum TownStop {
  ramen(
    'Quán mì Sumi',
    'Sumi',
    '何を食べたいですか。',
    'はい、どうぞ！',
    'Gọi món',
    2,
    TutorStage.cafe,
  ),
  home(
    'Nhà của Cốm',
    'Hana',
    'ご飯の前に、何をしますか。',
    'いただきます！',
    'Chuẩn bị cơm',
    12,
    TutorStage.weekend,
  ),
  plaza(
    'Quảng trường',
    'Aoi',
    '疲れましたね。',
    'そうしましょう！',
    'Rủ bạn nghỉ',
    40,
    TutorStage.cafe,
  ),
  library(
    'Thư viện',
    'Rin',
    '何かお探しですか。',
    'はい、どうぞ。',
    'Xin phép',
    4,
    TutorStage.cafe,
  ),
  shop(
    'Cửa hàng',
    'Kenta',
    '何を買いたいですか。',
    'こちらです！',
    'Mua sắm',
    2,
    TutorStage.shop,
  ),
  station(
    'Nhà ga',
    'Nao',
    'どこへ行きたいですか。',
    'いってらっしゃい！',
    'Chọn điểm đến',
    2,
    TutorStage.station,
  ),
  haru(
    'Quán mì Sumi',
    'Haru',
    '何を食べていますか。',
    'おいしそうですね！',
    'Kể món đang ăn',
    3,
    TutorStage.cafe,
  ),
  ren(
    'Quảng trường',
    'Ren',
    '週末はどうしますか。',
    'いいですね！',
    'Kể dự định',
    8,
    TutorStage.weekend,
  ),
  jun(
    'Thư viện',
    'Jun',
    'どの本ですか。',
    'はい、読みますね。',
    'Nhờ đọc sách',
    37,
    TutorStage.shop,
  ),
  mio('Cửa hàng', 'Mio', 'いらっしゃいませ！', '五百円です。', 'Hỏi giá', 15, TutorStage.shop),
  toma(
    'Nhà ga',
    'Toma',
    '新幹線に乗ったことがありますか。',
    'そうですか！',
    'Kể trải nghiệm',
    1,
    TutorStage.station,
  ),
  breakfast(
    'Nhà của Cốm',
    'Hana',
    '朝は何をしますか。',
    'いいですね！',
    'Bữa sáng',
    18,
    TutorStage.weekend,
  ),
  supper(
    'Nhà của Cốm',
    'Hana',
    '晩ご飯の後は？',
    'いいですね！',
    'Sau bữa tối',
    12,
    TutorStage.cafe,
  ),
  sweets(
    'Quán mì Sumi',
    'Sumi',
    '夜にケーキを食べてもいい？',
    'じゃ、明日にします。',
    'Khuyên Sumi',
    42,
    TutorStage.cafe,
  ),
  study(
    'Thư viện',
    'Rin',
    '毎日何をしますか。',
    'すごいですね！',
    'Giờ tự học',
    18,
    TutorStage.cafe,
  ),
  festival(
    'Quảng trường',
    'Aoi',
    '春になると、どうなりますか。',
    'きれいですね！',
    'Ngắm hoa',
    63,
    TutorStage.cafe,
  ),
  shrine(
    'Đền nhỏ',
    'Yui',
    'ここは撮影禁止です。',
    'わかりました。',
    'Nhắc bạn',
    5,
    TutorStage.shop,
  );

  const TownStop(
    this.title,
    this.host,
    this.greeting,
    this.reply,
    this.action,
    this.number,
    this.stage,
  );
  final String title, host, greeting, reply, action;
  final int number;
  final TutorStage stage;
  String get id =>
      '10000000-0000-0000-0000-${number.toString().padLeft(12, "0")}';
  TutorUnit get unit => tutorById[id]!;
  TutorPrompt get prompt => unit.prompt(stage);
  TownStop get place => switch (this) {
    breakfast || supper => home,
    study => library,
    haru || sweets => ramen,
    ren || festival => plaza,
    jun => library,
    mio => shop,
    toma => station,
    _ => this,
  };
  TownStop? get guest => values
      .where(
        (s) => s.place == place && s != place && s != festival && !s.scheduled,
      )
      .firstOrNull;
  bool get scheduled =>
      this == breakfast || this == supper || this == sweets || this == study;
  TownStop? activity(int hour) => switch (place) {
    home when hour >= 5 && hour < 11 => breakfast,
    home when hour >= 18 || hour < 5 => supper,
    ramen when hour >= 18 || hour < 5 => sweets,
    library when hour >= 8 && hour < 18 => study,
    _ => null,
  };
  static TownStop? forLesson(String id, TutorStage? stage) {
    final matching = values.where((s) => s.id == id);
    return matching.where((s) => s.stage == stage).firstOrNull ??
        matching.firstOrNull;
  }

  static bool festivalOpen(Map<String, TutorCheckpoint> progress) => values.any(
    (s) => s != festival && progress[s.id]?.stage == TutorStage.complete,
  );
  static TownStop? parse(String name) =>
      values.where((s) => s.name == name).firstOrNull;
}
