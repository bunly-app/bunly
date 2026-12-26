// Local scoring of consented reference images only. Never export readings.
import 'dart:convert';
import 'dart:io';
import 'package:bunly/features/ocr/domain/sign_reading.dart';

const groups = {'station', 'rules', 'menu', 'print', 'vertical'};
const modes = {'crop', 'contrast', 'guided'};

class _Totals {
  int errors = 0, letters = 0, exact = 0;
  final times = <int>[];
  void add(String target, String read, int ms) {
    final d = signDistance(target, read);
    errors += d;
    letters += target.replaceAll(RegExp(r'[\s　]'), '').runes.length;
    if (d == 0) exact++;
    times.add(ms);
  }

  Map<String, num> report() {
    times.sort();
    return {
      'images': times.length,
      'characters': letters,
      'edits': errors,
      'cer': errors / letters,
      'exact': exact,
      'needsEdit': times.length - exact,
      'p50ms': times[(times.length * .5).ceil() - 1],
      'p95ms': times[(times.length * .95).ceil() - 1],
    };
  }
}

/// A fixed crop and its processed variants must have the same reference.
/// Full-page substring hits must never be compared to crop-level CER.
Map<String, Object> score(
  List<Map<String, dynamic>> manifest,
  Iterable<Map<String, dynamic>> runs, {
  bool holdout = true,
}) {
  final ids = <String, Map<String, dynamic>>{};
  final sources = <String>{};
  final seen = <String, Set<String>>{};
  final totals = <String, _Totals>{};
  for (final item in manifest) {
    final id = item['id'].toString();
    final target = item['target'];
    if (item['id'] == null ||
        id.isEmpty ||
        ids.containsKey(id) ||
        target is! String ||
        target.trim().isEmpty ||
        item['source'] is! String ||
        (item['source'] as String).trim().isEmpty ||
        !sources.add(item['source'] as String)) {
      throw const FormatException(
        'Invalid, duplicate or missing reference/source',
      );
    }
    if (holdout &&
        (!groups.contains(item['group']) ||
            item['reviewed'] != true ||
            item['tuned'] != false ||
            item['rights'] is! String ||
            (item['rights'] as String).trim().isEmpty)) {
      throw const FormatException('Require reviewed, licensed, unseen images');
    }
    ids[id] = item;
    seen[id] = {};
  }
  if (ids.isEmpty ||
      (holdout &&
          groups.any(
            (g) => manifest.where((r) => r['group'] == g).length != 6,
          ))) {
    throw const FormatException('Need six independent images per group');
  }
  for (final row in runs) {
    final id = row['id'].toString();
    final ref = ids[id];
    final mode = row['mode'];
    final ms = row['ms'];
    final read = row['read'];
    if (ref == null ||
        row['id'] == null ||
        row['target'] != ref['target'] ||
        ms is! int ||
        ms < 0 ||
        read is! String) {
      throw const FormatException('Invalid result or changed reference');
    }
    if (mode == 'full') continue;
    if (!modes.contains(mode) || !seen[id]!.add(mode as String)) {
      throw const FormatException('Unexpected or duplicate mode');
    }
    for (final group in ['all', if (holdout) ref['group']]) {
      (totals['$group/$mode'] ??= _Totals()).add(
        ref['target'] as String,
        read,
        ms,
      );
    }
  }
  if (seen.values.any((v) => !v.containsAll(modes))) {
    throw const FormatException(
      'Missing results. Record blank recognitions as empty strings.',
    );
  }
  return {
    'set': holdout ? 'holdout' : 'development only',
    for (final e in totals.entries) e.key: e.value.report(),
  };
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'dart tool/ocr/score.dart <manifest.json | --fixtures> <UTF-8 log>',
    );
    exitCode = 64;
    return;
  }
  final fixtures = args.first == '--fixtures';
  final refs = fixtures
      ? [
          for (final (i, s) in streetSigns.indexed)
            <String, dynamic>{
              'id': i,
              'target': s.reference,
              'source': s.asset,
            },
        ]
      : (jsonDecode(File(args.first).readAsStringSync()) as List)
            .cast<Map<String, dynamic>>();
  const marker = 'BUNLY_OCR ';
  final lines = File(args.last).readAsLinesSync();
  final runs = lines
      .where((s) => s.contains(marker))
      .map(
        (s) =>
            jsonDecode(s.substring(s.indexOf(marker) + marker.length))
                as Map<String, dynamic>,
      );
  stdout.writeln(
    const JsonEncoder.withIndent(
      '  ',
    ).convert(score(refs, runs, holdout: !fixtures)),
  );
}
