import 'dart:convert';
import 'dart:io';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/grammar/domain/sample_audio.dart';
import 'package:bunly/features/practice/data/local_tutor.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/practice/domain/tutor_units.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Meaning feedback is specific to a known intention, never an automatic pass',
    () {
      TutorResult check(
        String pattern,
        String text, {
        TutorStage scene = TutorStage.weekend,
      }) => tutorUnits
          .singleWhere((u) => u.pattern == pattern)
          .check(scene, text);
      expect(check('〜たい', '映画を見たくないです。'), TutorResult.negativeWish);
      expect(check('〜たい', '映画を見たくありません。'), TutorResult.negativeWish);
      expect(check('〜たい', '不明なたくないです。'), TutorResult.unknown);
      expect(
        check('〜てもいい', 'ここで写真を撮ってはいけません。'),
        TutorResult.banInsteadOfPermission,
      );
      expect(
        check('〜てはいけない', 'ここでタバコを吸ってもいいです。'),
        TutorResult.permissionInsteadOfBan,
      );
      expect(
        check('〜なければならない', '切符を買わなくてもいいです。'),
        TutorResult.choiceInsteadOfObligation,
      );
      expect(
        check('〜なくてもいい', '切符を買わなければなりません。'),
        TutorResult.obligationInsteadOfChoice,
      );
      expect(check('〜なくてもいい', '宿題をしなければなりません。'), TutorResult.unknown);
      expect(check('〜てもいい', 'しゃしんをとってもいいですか？'), TutorResult.correct);
      expect(
        check('〜てもいい', 'パソコンをつかってもいいですか', scene: TutorStage.cafe),
        TutorResult.correct,
      );
      expect(check('〜ながら', 'おんがくをききながらべんきょうします。'), TutorResult.correct);
    },
  );

  test(
    'Beginners can mix kana and kanji without skipping the target pattern',
    () {
      TutorResult check(
        String pattern,
        String input, [
        TutorStage stage = TutorStage.weekend,
      ]) => tutorUnits
          .singleWhere((unit) => unit.pattern == pattern)
          .check(stage, input);
      expect(check('〜は〜です', 'わたしは 学生です。'), TutorResult.correct);
      expect(check('〜は〜です', 'わたしはだいがくせいです'), TutorResult.correct);
      expect(
        check('〜は〜です', 'あしたはにちようびです', TutorStage.cafe),
        TutorResult.correct,
      );
      expect(check('〜は〜です', 'あしたはにちようびです'), TutorResult.different);
      expect(check('〜は〜です', '学生です'), isNot(TutorResult.correct));
      expect(check('〜は〜です', '私は先生です'), isNot(TutorResult.correct));
      expect(check('〜を', 'あさごはんをたべます'), TutorResult.correct);
      expect(check('〜を', '朝ご飯が食べます'), TutorResult.ending);
      expect(check('〜を', '朝ご飯をたべますか'), isNot(TutorResult.correct));
      expect(check('〜に（時間）', 'まいあさ６時におきます'), TutorResult.correct);
      expect(check('〜ことができる', 'にほんごをはなすことができます'), TutorResult.correct);
      expect(check('〜ことができる', 'ことができます'), isNot(TutorResult.correct));
      expect(check('〜たことがある', 'にほんへいったことがあります'), TutorResult.correct);
      expect(check('〜たことがある', 'にほんへいったことがある'), TutorResult.correct);
      expect(check('〜は〜です', '母が先生です', TutorStage.station), TutorResult.ending);
      expect(check('〜に（時間）', '毎朝6時で起きます'), TutorResult.ending);
    },
  );

  test('All 90 catalog entries open a matching lesson with audio', () {
    final catalog =
        jsonDecode(File('assets/data/grammar.json').readAsStringSync()) as List;
    expect(catalog, hasLength(90));
    expect(tutorById, hasLength(90));
    expect(tutorUnits, hasLength(90));
    for (final unit in tutorUnits) {
      final entry = catalog.singleWhere((e) => e['id'] == unit.id);
      expect(findTutor(unit.id, entry['pattern']), same(unit));
      expect(unit.level, entry['level']);
      expect(findTutor(unit.id, '〜'), isNull);
      expect(sampleAudio[unit.sample], isNotNull, reason: unit.sample);
      // The original ten tutors have their own introductory dialogues.
      // The added lessons teach the catalog example as their first exercise.
      if (tutorUnits.take(10).contains(unit)) continue;
      expect(unit.sample, entry['grammar_examples'][0]['sentence_ja']);
      expect(
        unit.check(TutorStage.weekend, unit.sample),
        TutorResult.correct,
        reason: unit.pattern,
      );
    }
  });
  for (final unit in tutorUnits) {
    test(
      '${unit.pattern} accepts alternatives in context and defers unfamiliar inputs',
      () {
        expect(unit.prompts, hasLength(4));
        expect(unit.prompts.map((p) => p.question).toSet(), hasLength(4));
        final seen = <String>{};
        for (final stage in TutorStage.values.take(4)) {
          final prompt = unit.prompt(stage);
          expect(prompt.answers.length, greaterThanOrEqualTo(2));
          for (final a in prompt.answers) {
            expect(seen.add(unit.normalizeAnswer(a)), isTrue, reason: a);
            expect(unit.check(stage, ' $a。'), TutorResult.correct, reason: a);
            if (stage != TutorStage.weekend) {
              expect(
                unit.check(stage, unit.prompts.first.example),
                isNot(TutorResult.correct),
              );
            }
          }
          for (final s in [
            '',
            '？',
            '言葉',
            '違う。${prompt.example}',
            '${prompt.example}いいえ',
          ]) {
            expect(unit.check(stage, s), isNot(TutorResult.correct), reason: s);
          }
        }
      },
    );
  }
  test(
    'Hints survive closing and cannot grant mastery across restarts or units',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      TutorLesson reopen() => TutorLesson(LocalTutorStore(db, 'demo', 'owner'));
      final id = tutorUnits.last.id;
      await reopen().advance(TutorStage.weekend, assisted: false, id: id);
      await reopen().markHelp(id, TutorStage.cafe);
      expect((await reopen().progress())[id]?.assisted, isTrue);
      expect(
        await reopen().advance(TutorStage.cafe, assisted: false, id: id),
        TutorStage.station,
      );
      expect(await reopen().resume(), isNull);
      expect(
        await reopen().advance(TutorStage.station, assisted: false, id: id),
        TutorStage.complete,
      );
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );
}
