import 'dart:io';

import 'package:bunly/features/practice/domain/intent_coach.dart';

void main() {
  final timer = Stopwatch()..start();
  final model = LocalIntentModel();
  stdout.writeln(
    '${LocalIntentModel.version} trainUs=${timer.elapsedMicroseconds} '
    'examples=${LocalIntentModel.training.length * 2 + LocalIntentModel.otherExamples.length + LocalIntentModel.contrasts.length}',
  );
  var hits = 0, misses = 0, abstained = 0;
  final latencies = <int>[];
  for (final pair in IntentPair.values) {
    for (final choice in [0, 1]) {
      final key = [Intent.permission, Intent.request][choice];
      timer.reset();
      final raw = model.predict(pair, choice);
      final us = timer.elapsedMicroseconds;
      latencies.add(us);
      if (raw == null) {
        abstained++;
      } else if (raw == key) {
        hits++;
      } else {
        misses++;
      }
      stdout.writeln(
        '${pair.name}.$choice expected=${key.name} raw=${raw?.name ?? "abstain"} us=$us',
      );
    }
  }
  latencies.sort();
  final mid = latencies.length ~/ 2;
  final controls = model.checkControls();
  stdout.writeln('raw controls=$controls');
  stdout.writeln(
    'hits=$hits misses=$misses abstained=$abstained '
    'controlsRejected=${controls.where((p) => p == null).length}/${controls.length} '
    'medianUs=${(latencies[mid - 1] + latencies[mid]) / 2} maxUs=${latencies.last}',
  );
}
