import '../../practice/domain/tutor.dart';

import 'town_stop.dart';
import 'town_journal.dart';

enum VisitOutcome { practice, transferred, replay }

/// Only the pending prompt can certify transfer. First visits count as practice.
class RamenVisit {
  const RamenVisit(this.lesson, [this.stop = TownStop.ramen, this.journal]);
  final TutorLesson lesson;
  final TownStop stop;
  final JournalStore? journal;
  RamenVisit at(TownStop target) => RamenVisit(lesson, target, journal);
  Future<TutorCheckpoint?> read() async => (await lesson.progress())[stop.id];

  bool eligible(TutorStage? stage) =>
      stage == stop.stage || stage == null || stage == TutorStage.weekend;
  Future<void> help() async {
    if (eligible((await read())?.stage)) {
      await lesson.markHelp(stop.id, stop.stage);
    }
  }

  TutorResult check(String input) => stop.unit.check(stop.stage, input);

  Future<VisitOutcome> accept(String input, {bool assisted = false}) async {
    if (check(input) != TutorResult.correct) {
      throw ArgumentError('Invalid turn');
    }
    Future<VisitOutcome> save() => _advance(assisted);
    return journal?.record(stop, save) ?? save();
  }

  Future<VisitOutcome> _advance(bool assisted) async {
    final point = await read();
    if (point?.stage == TutorStage.complete) return VisitOutcome.replay;
    if (eligible(point?.stage)) {
      final next = await lesson.advance(
        stop.stage,
        id: stop.id,
        assisted: assisted || point?.stage != stop.stage || point!.assisted,
      );
      if (next == TutorStage.complete) return VisitOutcome.transferred;
    }
    return VisitOutcome.practice;
  }
}
