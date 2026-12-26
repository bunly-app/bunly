import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import '../domain/tutor.dart';

/// Local only. The checkpoint contains neither the answer nor an audio path.
class LocalTutorStore implements TutorStore {
  const LocalTutorStore(this.db, this.namespace, this.owner);
  final AppDatabase db;
  final String namespace, owner;
  static const table = 'local_tutor_v1';
  @override
  Future<Map<String, TutorCheckpoint>> readAll() async {
    final rows =
        await (db.select(db.personalRecords)..where(
              (t) =>
                  t.ownerId.equals(owner) &
                  t.namespace.equals(namespace) &
                  t.entityTable.equals(table),
            ))
            .get();
    final result = <String, TutorCheckpoint>{};
    for (final row in rows) {
      final assisted = row.payload.startsWith('help:');
      final name = assisted ? row.payload.substring(5) : row.payload;
      final stage = TutorStage.values.where((s) => s.name == name).firstOrNull;
      if (stage != null) {
        result[row.recordId] = (stage: stage, assisted: assisted);
      }
    }
    return result;
  }

  @override
  Future<void> save(String id, TutorCheckpoint point) async {
    await db
        .into(db.personalRecords)
        .insertOnConflictUpdate(
          PersonalRecordsCompanion.insert(
            ownerId: owner,
            namespace: namespace,
            entityTable: table,
            recordId: id,
            payload: point.assisted
                ? 'help:${point.stage.name}'
                : point.stage.name,
          ),
        );
  }
}
