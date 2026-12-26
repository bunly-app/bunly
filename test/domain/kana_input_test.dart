import 'package:bunly/features/practice/domain/kana_input.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Latin keyboard drafts can supply a Japanese answer in both contexts',
    () {
      for (final entry in {
        'Udon wo tabetai desu.': TutorStage.cafe,
        'soba wo tabetai': TutorStage.cafe,
        'toukyou ni ikitai desu': TutorStage.station,
        '京都に ikitai': TutorStage.station,
      }.entries) {
        expect(
          const CheckTai()(entry.value, hiraganaCandidate(entry.key)!),
          TutorResult.correct,
        );
      }
    },
  );
  test(
    'Incomplete drafts stay untouched and valid input retains small kana',
    () {
      expect(hiraganaCandidate('tabetaik'), isNull);
      expect(hiraganaCandidate('日本語'), isNull);
      expect(hiraganaCandidate('test'), isNull);
      expect(hiraganaCandidate('kitte'), 'きって');
      expect(hiraganaCandidate("kin'en"), 'きんえん');
      expect(hiraganaCandidate('kyouto'), 'きょうと');
    },
  );
}
