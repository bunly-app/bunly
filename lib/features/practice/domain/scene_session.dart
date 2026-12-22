enum SceneTurn { photo, flash }

enum SceneIssue { none, actor, action, polarity, form, uncertain }

extension SceneAdvice on SceneIssue {
  String get advice => switch (this) {
    SceneIssue.actor =>
      'Bạn đang nhờ nhân viên làm hộ. Hãy đổi phần cuối để xin phép tự làm.',
    SceneIssue.action => 'Kiểm tra lại việc bạn muốn xin phép.',
    SceneIssue.polarity => 'Bạn đang hỏi liệu mình có thể không làm việc đó.',
    SceneIssue.form => 'Đổi động từ sang thể て trước もいいですか。',
    SceneIssue.uncertain =>
      'Chưa đủ thông tin để đối chiếu. Bạn có thể thử câu khác hoặc xem mẫu.',
    SceneIssue.none => 'Bạn đã hỏi đúng cách.',
  };
}

extension SceneTask on SceneTurn {
  String get stem => this == SceneTurn.photo ? '写真を撮って' : 'フラッシュを使って';
  String get sample => '$stemもいいですか。';
  SceneIssue judge(String raw) {
    final s = raw
        .replaceAll(RegExp(r'[\s　]'), '')
        .replaceFirst(RegExp(r'[。?？]+$'), '');
    final normalized = s.replaceFirst(RegExp(r'^(?:すみません、)?(?:私が|ここで)*'), '');
    for (final turn in SceneTurn.values) {
      final base = turn.stem;
      final root = base.substring(0, base.length - 2);
      final prefix = turn == SceneTurn.photo ? '写真を' : 'フラッシュを';
      if (normalized.startsWith(prefix) && turn != this) {
        return SceneIssue.action;
      }
      if (turn != this) continue;
      if (normalized.startsWith(base)) {
        final end = normalized.substring(base.length);
        if (RegExp(r'^も?(いい|よろしい)ですか$').hasMatch(end)) return SceneIssue.none;
        if (RegExp(r'^(ください|いただけますか|もらえますか|くれますか)$').hasMatch(end)) {
          return SceneIssue.actor;
        }
      }
      if (normalized == '$rootらなくてもいいですか' || normalized == '$rootわなくてもいいですか') {
        return SceneIssue.polarity;
      }
      if (normalized.startsWith(root) &&
          normalized.endsWith('もいいですか') &&
          RegExp(
            r'^(る|う|ります|います)もいいですか$',
          ).hasMatch(normalized.substring(root.length))) {
        return SceneIssue.form;
      }
    }
    if (RegExp(r'^(?:動画|ビデオ|映画)を撮っても?(?:いい|よろしい)ですか$').hasMatch(normalized)) {
      return SceneIssue.action;
    }
    return SceneIssue.uncertain;
  }
}

class LessonCheckpoint {
  const LessonCheckpoint(
    this.run, {
    required this.repaired,
    required this.hintUsed,
    this.flashHelp = false,
    this.flashRetry = false,
  });
  final String run;
  final bool repaired;
  final bool hintUsed;
  final bool flashHelp, flashRetry;

  LessonCheckpoint rememberFlash({bool help = false, bool retry = false}) =>
      LessonCheckpoint(
        run,
        repaired: repaired,
        hintUsed: hintUsed,
        flashHelp: flashHelp || help,
        flashRetry: flashRetry || retry,
      );

  String get contextLine {
    if (flashHelp) return 'Bạn đã xem gợi ý cho câu hỏi về đèn flash.';
    if (flashRetry) return 'Bạn đang sửa câu hỏi về đèn flash.';
    if (hintUsed) {
      return repaired
          ? 'Bạn vừa sửa câu xin phép chụp ảnh với gợi ý.'
          : 'Bạn đã xin phép chụp ảnh với gợi ý.';
    }
    return repaired
        ? 'Bạn vừa sửa câu để xin phép tự chụp ảnh.'
        : 'Bạn đã xin phép chụp ảnh ngay lần đầu.';
  }

  String summary({required bool hint, required bool retried}) {
    if (hint || flashHelp || hintUsed) {
      return 'Bạn đã dùng gợi ý. Thử hỏi lại vào ngày mai.';
    }
    if (retried || flashRetry) return 'Bạn đã sửa được câu hỏi về đèn flash.';
    return 'Bạn tự hỏi về đèn flash đúng ngay lần đầu.';
  }

  Map<String, Object> toJson() => {
    'scene': 'museum.permission.v1',
    'v': flashHelp || flashRetry ? 2 : 1,
    if (flashHelp || flashRetry) ...{
      'flashHelp': flashHelp,
      'flashRetry': flashRetry,
    },
    'run': run,
    'next': 'flash',
    'revision': repaired ? 2 : 1,
    'branch': repaired ? 'repaired_request' : 'direct_permission',
    'hintUsed': hintUsed,
  };
  factory LessonCheckpoint.parse(Map<String, dynamic> data) {
    final run = data['run'];
    if (run is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(run) ||
        data['hintUsed'] is! bool) {
      throw const FormatException();
    }
    final result = LessonCheckpoint(
      run,
      repaired: data['branch'] == 'repaired_request',
      hintUsed: data['hintUsed'] as bool,
      flashHelp: data['flashHelp'] == true,
      flashRetry: data['flashRetry'] == true,
    );
    final expected = result.toJson();
    if (data.length != expected.length ||
        expected.entries.any((e) => data[e.key] != e.value)) {
      throw const FormatException();
    }
    return result;
  }
}

abstract interface class SceneBridge {
  Future<String> publish(LessonCheckpoint point);
  Future<String> status(String code);
  Future<void> cancel(String code);
}

abstract interface class SceneStore {
  Future<LessonCheckpoint?> read();
  Future<void> save(LessonCheckpoint? point);
}
