import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import '../domain/town_journal.dart';
import '../domain/town_stop.dart';

/// Calendar days come from the device, never the scene clock.
/// Three distinct days per activity suffice for the highest relationship.
class LocalJournal implements JournalStore {
  LocalJournal(this.db, this.namespace, this.owner, {this.now = DateTime.now});
  final AppDatabase db;
  final String namespace, owner;
  final DateTime Function() now;
  static const table = 'local_harumachi_v1';

  @override
  Future<TownJournal> read() async {
    final rows =
        await (db.select(db.personalRecords)..where(
              (r) =>
                  r.namespace.equals(namespace) &
                  r.ownerId.equals(owner) &
                  r.entityTable.equals(table),
            ))
            .get();
    final days = <TownStop, Set<String>>{};
    for (final r in rows) {
      final stop = TownStop.parse(r.recordId);
      if (stop == null) continue;
      final valid = r.payload
          .split(',')
          .where(
            (s) =>
                s.length == 10 &&
                DateTime.tryParse(s)?.toIso8601String().split('T').first == s,
          )
          .take(3)
          .toSet();
      if (valid.isNotEmpty) days[stop] = valid;
    }
    return TownJournal(days);
  }

  @override
  Future<T> record<T>(TownStop stop, Future<T> Function() applyLesson) =>
      db.transaction(() async {
        final result = await applyLesson();
        final days = (await read()).days[stop] ?? <String>{};
        final day = now().toLocal().toIso8601String().split('T').first;
        if (days.length < 3 && days.add(day)) {
          await db
              .into(db.personalRecords)
              .insertOnConflictUpdate(
                PersonalRecordsCompanion.insert(
                  namespace: namespace,
                  ownerId: owner,
                  entityTable: table,
                  recordId: stop.name,
                  payload: days.join(','),
                ),
              );
        }
        return result;
      });
}
