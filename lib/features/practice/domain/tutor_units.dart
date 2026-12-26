import 'tutor.dart' show TutorResult, TutorStage, CheckTai, taiId;

part 'tutor_n5.dart';
part 'tutor_n4.dart';
part 'tutor_readings.dart';

class TutorPrompt {
  const TutorPrompt(this.place, this.question, this.answers);
  final String place, question;
  final List<String> answers;
  String get example => '${answers.first}。';
}

/// Each unit has one practice scene, followed by three independent prompts.
class TutorUnit {
  const TutorUnit(
    this.id,
    this.pattern,
    this.level,
    this.meaning,
    this.stem,
    this.from,
    this.to,
    this.rule,
    this.sample,
    this.translation,
    this.errors,
    this.prompts,
  );
  final String id,
      pattern,
      level,
      meaning,
      stem,
      from,
      to,
      rule,
      sample,
      translation,
      errors;
  final List<TutorPrompt> prompts;

  TutorPrompt prompt(TutorStage stage) => prompts[stage.index];

  bool get _keepTopic => pattern == '〜は〜です' || pattern == '〜も';

  String normalizeAnswer(String input) =>
      normalizeTutor(input, keepTopic: _keepTopic);

  TutorResult check(TutorStage stage, String input) {
    if (stage == TutorStage.complete) return TutorResult.unknown;
    if (id == taiId) return const CheckTai()(stage, input);
    final text = normalizeAnswer(input);
    if (text.isEmpty) return TutorResult.unknown;
    final typed = _normalizeEnding(_compactTutor(input, keepTopic: _keepTopic));
    for (final item in prompts) {
      if (item.answers.any(
        (a) =>
            normalizeAnswer(a) == text ||
            _matchesReading(
              _normalizeEnding(_compactTutor(a, keepTopic: _keepTopic)),
              typed,
            ),
      )) {
        return item == prompt(stage)
            ? TutorResult.correct
            : TutorResult.different;
      }
    }
    // Diagnose a reversed meaning only when the rest matches this scene.
    final contrast = switch (pattern) {
      '〜てもいい' => ('てはいけない', 'てもいいですか', TutorResult.banInsteadOfPermission),
      '〜てはいけない' => ('てもいい', 'てはいけない', TutorResult.permissionInsteadOfBan),
      '〜なくてもいい' => (
        'なければならない',
        'なくてもいい',
        TutorResult.obligationInsteadOfChoice,
      ),
      '〜なければならない' => (
        'なくてもいい',
        'なければならない',
        TutorResult.choiceInsteadOfObligation,
      ),
      _ => null,
    };
    if (contrast != null) {
      final (opposite, expected, feedback) = contrast;
      final phrase = opposite == 'てもいい'
          ? text.replaceFirst(RegExp(r'てもいいです(?:か)?$'), 'てもいい')
          : text;
      if (phrase.endsWith(opposite)) {
        final candidate =
            phrase.substring(0, phrase.length - opposite.length) + expected;
        if (prompt(stage).answers.any((a) => normalizeTutor(a) == candidate)) {
          return feedback;
        }
      }
    }
    if (errors.split('|').any(text.contains)) return TutorResult.ending;
    final particle = _particles[pattern];
    if (particle != null) {
      for (final a in prompt(stage).answers) {
        final expected = normalizeAnswer(a);
        for (
          var index = expected.indexOf(particle);
          index >= 0;
          index = expected.indexOf(particle, index + 1)
        ) {
          for (final swap in ['', 'を', 'が', 'で', 'に', 'と', 'は', 'の', 'も']) {
            if (expected.replaceRange(index, index + particle.length, swap) ==
                text) {
              return TutorResult.ending;
            }
          }
        }
      }
    }
    return TutorResult.unknown;
  }
}

const _particles = {
  '〜は〜です': 'は',
  '〜も': 'も',
  '〜を': 'を',
  '〜の〜': 'の',
  '〜に（時間）': 'に',
  '〜で（場所）': 'で',
  '〜で（手段・道具）': 'で',
  '〜と（共同）': 'と',
  '〜がほしい': 'が',
};

String _compactTutor(String input, {required bool keepTopic}) => input
    .replaceAllMapped(
      RegExp(r'[０-９]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    )
    .replaceAll(RegExp(r'[\s　、,]'), '')
    .replaceFirst(RegExp(r'[。.!！?？]+$'), '')
    .replaceFirstMapped(
      RegExp(r'^(?:私|わたし|僕|ぼく)は'),
      (m) => keepTopic ? m[0]! : '',
    );

String _normalizeEnding(String input) => input
    .replaceFirst(RegExp(r'つもりです$'), 'つもりだ')
    .replaceFirst(RegExp(r'てはいけません$'), 'てはいけない')
    .replaceFirst(RegExp(r'なければなりません$'), 'なければならない')
    .replaceFirst(RegExp(r'なくてもいいです$'), 'なくてもいい')
    .replaceFirst(RegExp(r'ことがあります$'), 'ことがある')
    .replaceFirst(RegExp(r'ています$'), 'ている')
    .replaceFirst(RegExp(r'でいます$'), 'でいる');

String normalizeTutor(String input, {bool keepTopic = false}) =>
    _normalizeEnding(
      _compactTutor(input, keepTopic: keepTopic)
          .replaceAll('友だち', '友達')
          .replaceAll('ともだち', '友達')
          .replaceAll('おみやげ', 'お土産')
          .replaceAll('たばこ', 'タバコ')
          .replaceAll('しゃしん', '写真')
          .replaceAll('すし', '寿司')
          .replaceAll('えいが', '映画')
          .replaceAll('でんしゃ', '電車')
          .replaceAll('べんきょう', '勉強')
          .replaceAll('たべ', '食べ')
          .replaceAll('きっぷ', '切符')
          .replaceAll('しゅくだい', '宿題')
          .replaceAll('がっこう', '学校')
          .replaceAll('おんがく', '音楽')
          .replaceAll('きょうと', '京都')
          .replaceAll('とうきょう', '東京')
          .replaceAll('にほん', '日本')
          .replaceAll('スマートフォン', 'スマホ')
          .replaceAll('けいたいでんわ', '携帯電話')
          .replaceAll('しんかんせん', '新幹線')
          .replaceAll('しゅうまつ', '週末')
          .replaceAll('ごはん', 'ご飯')
          .replaceAll('えき', '駅')
          .replaceAll('でんわ', '電話')
          .replaceAll('おかね', 'お金')
          .replaceAll('まど', '窓')
          .replaceAll('つかって', '使って')
          .replaceAll('あけても', '開けても')
          .replaceAll('とってもいい', '撮ってもいい')
          .replaceAll('のらなければ', '乗らなければ')
          .replaceAll('ききながら', '聞きながら'),
    );

const tutorUnits = <TutorUnit>[
  TutorUnit(
    '10000000-0000-0000-0000-000000000002',
    '〜たい',
    'N5',
    'Muốn làm việc gì',
    '見',
    'ます',
    'たいです',
    'Bỏ ます rồi thêm たいです',
    '映画を見たいです。',
    'Tôi muốn xem phim.',
    'ますたい',
    [
      TutorPrompt('Cuối tuần', 'Cuối tuần bạn muốn làm gì?', [
        '映画を見たいです',
        '友達に会いたいです',
      ]),
      TutorPrompt('Ở quán ăn', 'Bạn muốn ăn món gì ở đây?', [
        'うどんを食べたいです',
        '寿司が食べたいです',
      ]),
      TutorPrompt('Tại nhà ga', 'Bạn muốn đi đâu?', ['京都へ行きたいです', '東京に行きたいです']),
      TutorPrompt('Cửa hàng', 'Bạn muốn mua gì?', ['本を買いたいです', '靴が買いたいです']),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000004',
    '〜てもいい',
    'N5',
    'Được phép làm việc gì',
    '撮',
    'る',
    'ってもいいですか',
    'Dùng thể て rồi thêm もいいですか để xin phép',
    'ここで写真を撮ってもいいですか。',
    'Tôi chụp ảnh ở đây được không?',
    '撮るても|使うても|開けるても|座るても',
    [
      TutorPrompt('Bảo tàng', 'Xin phép chụp ảnh tại đây.', [
        '写真を撮ってもいいですか',
        'ここで写真を撮ってもいいですか',
      ]),
      TutorPrompt('Thư viện', 'Xin phép dùng máy tính.', [
        'パソコンを使ってもいいですか',
        'ここでパソコンを使ってもいいですか',
      ]),
      TutorPrompt('Trên tàu', 'Xin phép ngồi ở đây.', [
        'ここに座ってもいいですか',
        'この席に座ってもいいですか',
      ]),
      TutorPrompt('Lớp học', 'Xin phép mở cửa sổ.', [
        '窓を開けてもいいですか',
        'この窓を開けてもいいですか',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000005',
    '〜てはいけない',
    'N5',
    'Không được làm việc gì',
    '吸',
    'う',
    'ってはいけません',
    'Dùng thể て rồi thêm はいけません để nói điều bị cấm',
    'ここでタバコを吸ってはいけません。',
    'Ở đây cấm hút thuốc.',
    '吸うては|使うては|走るては|撮るては',
    [
      TutorPrompt('Rạp phim', 'Nhắc bạn ở đây cấm hút thuốc.', [
        'ここでタバコを吸ってはいけません',
        'たばこを吸ってはいけません',
      ]),
      TutorPrompt('Phòng thi', 'Nhắc bạn không được dùng điện thoại.', [
        'スマホを使ってはいけません',
        '携帯電話を使ってはいけません',
      ]),
      TutorPrompt('Sân ga', 'Nhắc bạn không được chạy.', [
        '走ってはいけません',
        'ここで走ってはいけません',
      ]),
      TutorPrompt('Cửa hàng', 'Báo cho khách biết không được chụp ảnh.', [
        '写真を撮ってはいけません',
        'ここで写真を撮ってはいけません',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000008',
    '〜つもりだ',
    'N4',
    'Dự định làm việc gì',
    '行',
    'きます',
    'くつもりです',
    'Đặt động từ thể từ điển trước つもりです',
    '来年、日本へ行くつもりです。',
    'Năm sau tôi định đến Nhật.',
    'ますつもり',
    [
      TutorPrompt('Cuối tuần', 'Nói bạn định xem phim.', [
        '映画を見るつもりです',
        '週末に映画を見るつもりです',
      ]),
      TutorPrompt('Kỳ nghỉ', 'Bạn định đi đâu vào mùa hè?', [
        '京都へ行くつもりです',
        '北海道に行くつもりです',
        '東京へ行くつもりです',
        '大阪へ行くつもりです',
        '日本に行くつもりです',
      ]),
      TutorPrompt('Sân ga', 'Nói bạn định đi tàu điện.', [
        '電車で行くつもりです',
        '電車に乗るつもりです',
      ]),
      TutorPrompt('Hiệu sách', 'Bạn định mua gì?', [
        '本を買うつもりです',
        '漫画を買うつもりです',
        'ノートを買うつもりです',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000001',
    '〜たことがある',
    'N4',
    'Đã từng làm việc gì',
    '行',
    'く',
    'ったことがあります',
    'Đổi sang thể た, sau đó thêm ことがあります',
    '日本へ行ったことがあります。',
    'Tôi đã từng đến Nhật.',
    'ますことが|ましたことが|行きたことが|乗りたことが|買いたことが',
    [
      TutorPrompt('Du lịch', 'Kể tên một nơi bạn từng đến.', [
        '日本へ行ったことがあります',
        '京都に行ったことがあります',
        '大阪へ行ったことがあります',
        '東京に行ったことがあります',
      ]),
      TutorPrompt('Ẩm thực', 'Kể một món Nhật bạn từng ăn.', [
        '納豆を食べたことがあります',
        '寿司を食べたことがあります',
        'うどんを食べたことがあります',
        'ラーメンを食べたことがあります',
      ]),
      TutorPrompt('Nhà ga', 'Kể về một lần từng đi tàu cao tốc.', [
        '新幹線に乗ったことがあります',
        '日本で新幹線に乗ったことがあります',
      ]),
      TutorPrompt('Mua sắm', 'Kể một thứ từng mua ở Nhật.', [
        '日本で服を買ったことがあります',
        '日本で本を買ったことがあります',
        '日本で靴を買ったことがあります',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000003',
    '〜ている',
    'N5',
    'Đang thực hiện hành động',
    '読',
    'む',
    'んでいます',
    'Động từ đuôi む đổi thành んで trước います',
    '本を読んでいます。',
    'Tôi đang đọc sách.',
    '読みてい|待ちてい|食べるてい|買いてい',
    [
      TutorPrompt('Sân trường', 'Nói rằng bạn mình đang đọc sách.', [
        '友達は本を読んでいます',
        '友達が本を読んでいます',
      ]),
      TutorPrompt('Quán ăn', 'Bạn đang ăn gì?', [
        'うどんを食べています',
        'パンを食べています',
        '寿司を食べています',
        'ラーメンを食べています',
      ]),
      TutorPrompt('Nhà ga', 'Nói bạn đang đợi một người bạn.', [
        '友達を待っています',
        '駅で友達を待っています',
      ]),
      TutorPrompt('Cửa hàng', 'Nói bạn đang mua quà.', [
        'お土産を買っています',
        'プレゼントを買っています',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000012',
    '〜てから',
    'N5',
    'Sau khi làm A thì làm B',
    '洗',
    'う',
    'ってから',
    'Dùng thể て + から trước hành động thứ hai',
    '手を洗ってから、ご飯を食べます。',
    'Tôi rửa tay rồi mới ăn cơm.',
    '洗うてから|食べるてから|着きてから|帰りてから',
    [
      TutorPrompt('Ở nhà', 'Nói rằng bạn rửa tay rồi mới ăn.', [
        '手を洗ってからご飯を食べます',
        '手を洗ってから食べます',
      ]),
      TutorPrompt('Buổi tối', 'Ăn tối xong bạn làm gì?', [
        '晩ご飯を食べてから勉強します',
        '夕食を食べてから寝ます',
        '晩ご飯を食べてから本を読みます',
      ]),
      TutorPrompt('Ga đến', 'Nói rằng bạn sẽ gọi điện sau khi đến ga.', [
        '駅に着いてから電話します',
        '駅に着いてから母に電話します',
      ]),
      TutorPrompt('Sau giờ học', 'Nói rằng bạn về nhà rồi mới làm bài.', [
        '家に帰ってから宿題をします',
        '帰ってから宿題をします',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000006',
    '〜なければならない',
    'N4',
    'Phải làm việc gì',
    'し',
    'ます',
    'なければなりません',
    'Từ しない, thay い bằng ければなりません',
    '明日までに宿題をしなければなりません。',
    'Tôi phải làm bài tập chậm nhất vào ngày mai.',
    'ますなければ|買うなければ|出すなければ|乗るなければ|払うなければ',
    [
      TutorPrompt('Trước chuyến đi', 'Nói rằng bạn phải mua vé.', [
        '切符を買わなければなりません',
        'チケットを買わなければなりません',
      ]),
      TutorPrompt('Lớp học', 'Nói rằng hôm nay bạn phải nộp bài tập.', [
        '今日宿題を出さなければなりません',
        '今日中に宿題を提出しなければなりません',
      ]),
      TutorPrompt('Nhà ga', 'Bạn phải lên chuyến tàu này.', [
        'この電車に乗らなければなりません',
        'この列車に乗らなければなりません',
      ]),
      TutorPrompt('Cửa hàng', 'Nói rằng bạn phải trả tiền.', [
        'お金を払わなければなりません',
        '代金を払わなければなりません',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000007',
    '〜なくてもいい',
    'N4',
    'Không cần làm việc gì',
    '行',
    'きます',
    'かなくてもいいです',
    'Từ 行かない, thay い bằng くてもいいです',
    '今日は学校へ行かなくてもいいです。',
    'Hôm nay không cần đến trường.',
    'ますなくても|買うなくても|来るなくても|乗るなくても|払うなくても',
    [
      TutorPrompt('Rạp phim', 'Nói rằng không cần mua vé.', [
        '切符を買わなくてもいいです',
        'チケットを買わなくてもいいです',
      ]),
      TutorPrompt('Câu lạc bộ', 'Nói rằng ngày mai không cần đến.', [
        '明日は来なくてもいいです',
        '明日来なくてもいいです',
      ]),
      TutorPrompt('Đi bộ', 'Nói rằng không cần đi tàu.', [
        '電車に乗らなくてもいいです',
        '電車で行かなくてもいいです',
      ]),
      TutorPrompt('Quầy vé', 'Nói rằng không cần trả tiền.', [
        'お金を払わなくてもいいです',
        '代金を払わなくてもいいです',
      ]),
    ],
  ),
  TutorUnit(
    '10000000-0000-0000-0000-000000000009',
    '〜ながら',
    'N4',
    'Vừa làm việc này vừa làm việc khác',
    '聞',
    'きます',
    'きながら',
    'Bỏ ます rồi thêm ながら. Hai việc do cùng một người làm.',
    '音楽を聞きながら勉強します。',
    'Tôi vừa nghe nhạc vừa học.',
    'ますながら|聞くながら|飲むながら|歩くながら|見るながら',
    [
      TutorPrompt('Sau giờ học', 'Bạn vừa nghe nhạc vừa làm gì?', [
        '音楽を聞きながら勉強します',
        '音楽を聞きながら本を読みます',
        '音楽を聞きながら歩きます',
      ]),
      TutorPrompt('Quán cà phê', 'Vừa uống trà vừa trò chuyện.', [
        'お茶を飲みながら話します',
        'お茶を飲みながら友達と話します',
      ]),
      TutorPrompt('Đường về', 'Vừa đi bộ vừa nói chuyện.', [
        '歩きながら話します',
        '歩きながら友達と話します',
      ]),
      TutorPrompt('Đi chợ', 'Vừa xem danh sách vừa mua đồ.', [
        'リストを見ながら買い物をします',
        'メモを見ながら買い物をします',
      ]),
    ],
  ),
  ..._additionalN5,
  ..._additionalN4,
];
final tutorById = {for (final unit in tutorUnits) unit.id: unit};
TutorUnit? findTutor(String id, String pattern) {
  final unit = tutorById[id];
  return unit?.pattern == pattern ? unit : null;
}
