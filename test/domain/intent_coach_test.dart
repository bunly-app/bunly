import 'package:bunly/features/practice/domain/intent_coach.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('raw decisions on app samples and disjoint training phrases', () {
    final model = LocalIntentModel();
    final training = {
      for (final example in LocalIntentModel.training) ...[
        example.$1,
        example.$2,
      ],
      ...LocalIntentModel.contrasts,
      ...LocalIntentModel.otherExamples,
    };
    expect(training, hasLength(64));
    for (final pair in IntentPair.values) {
      for (final i in [0, 1]) {
        expect(training, isNot(contains(pair.sentence(i).replaceAll('。', ''))));
        final expected = i == 0 ? Intent.permission : Intent.request;
        final raw = model.predict(pair, i);
        if (pair == IntentPair.photo || pair == IntentPair.window) {
          expect(raw, expected);
        } else {
          expect(raw, anyOf(isNull, expected));
        }
      }
    }
    expect(model.checkControls(), everyElement(isNull));
  });

  test(
    'abstention, conflict and inference failure show the authored answer',
    () {
      final model = LocalIntentModel();
      expect(model.predict(IntentPair.luggage, 0), isNull);
      expect(IntentCoach(model.predict).explain(IntentPair.luggage, 0), (
        intent: Intent.permission,
        fromModel: false,
      ));
      for (final predict in <Prediction>[
        (_, _) => null,
        (_, _) => Intent.permission,
        (_, _) => throw Exception('offline'),
      ]) {
        expect(IntentCoach(predict).explain(IntentPair.photo, 1), (
          intent: Intent.request,
          fromModel: false,
        ));
      }
    },
  );
}
