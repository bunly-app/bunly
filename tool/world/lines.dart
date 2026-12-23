import 'dart:convert';
import 'dart:io';
import 'package:bunly/features/world/domain/town_stop.dart';
import 'package:bunly/features/world/domain/world_choices.dart';

void main() {
  File('build/world-lines.json').writeAsStringSync(
    jsonEncode({
      for (final stop in TownStop.values)
        for (final line in stop.lines) stop.clip(line): line,
    }),
  );
}
