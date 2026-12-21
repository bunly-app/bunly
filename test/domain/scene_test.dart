import 'package:bunly/features/practice/domain/scene_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('same situation, different actor, polarity and turn', () {
    const t = SceneTurn.photo;
    expect(t.judge(t.sample), SceneIssue.none);
    expect(t.judge('写真を撮ってください。'), SceneIssue.actor);
    expect(t.judge('写真を撮らなくてもいいですか。'), SceneIssue.polarity);
    expect(t.judge('写真を撮るもいいですか。'), SceneIssue.form);
    expect(t.judge('冷たいです。'), SceneIssue.uncertain);
    expect(SceneTurn.flash.judge(t.sample), SceneIssue.action);
    expect(SceneTurn.flash.judge('ここでフラッシュを使ってもよろしいですか？'), SceneIssue.none);
  });
  test('only versioned minimal checkpoints can be restored', () {
    for (final branch in [true, false]) {
      final p = LessonCheckpoint('a' * 32, repaired: branch, hintUsed: true);
      expect(LessonCheckpoint.parse(p.toJson()).repaired, branch);
      for (final extra in [
        {'v': 2},
        {'text': 'private'},
        {'next': 'photo'},
        {'revision': branch ? 1 : 2},
      ]) {
        expect(
          () => LessonCheckpoint.parse({...p.toJson(), ...extra}),
          throwsFormatException,
        );
      }
    }
  });
}
