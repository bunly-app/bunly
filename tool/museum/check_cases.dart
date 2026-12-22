import 'package:bunly/features/practice/domain/scene_session.dart';

// Shared offline smoke test for Dart VM and compiled JS. No platform imports.
void main() {
  for (final repaired in [false, true]) {
    final checkpoint = LessonCheckpoint.parse(
      LessonCheckpoint('a' * 32, repaired: repaired, hintUsed: false).toJson(),
    );
    if (checkpoint.repaired != repaired ||
        SceneTurn.photo.judge('写真を撮ってください。') != SceneIssue.actor ||
        SceneTurn.photo.judge('写真を撮ってもいいですか。') != SceneIssue.none ||
        SceneTurn.flash.judge('フラッシュを使ってもいいですか。') != SceneIssue.none ||
        SceneTurn.flash.judge('写真を撮ってもいいですか。') != SceneIssue.action) {
      throw StateError('Unexpected branch or issue');
    }
    for (final help in [false, true]) {
      final resumed = LessonCheckpoint.parse(
        checkpoint.rememberFlash(help: help, retry: true).toJson(),
      );
      final message = resumed.summary(hint: false, retried: false);
      if (resumed.repaired != repaired ||
          resumed.run != checkpoint.run ||
          !message.contains(help ? 'gợi ý' : 'đã sửa')) {
        throw StateError('Lost flash progress');
      }
      // ignore: avoid_print
      print('v2 ${resumed.toJson()['branch']} | $message');
    }
    // Same console output in the Dart VM and JS smoke test.
    // ignore: avoid_print
    print(
      '${checkpoint.toJson()['branch']} | ${checkpoint.contextLine} | ${checkpoint.summary(hint: false, retried: true)}',
    );
  }
}
