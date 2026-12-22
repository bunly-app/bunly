import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/companion.dart';

class LocalCompanionStore implements CompanionStore {
  const LocalCompanionStore(this.db, this.namespace, this.owner);
  final AppDatabase db;
  final String namespace, owner;
  static const _table = 'local_companion_v1';
  static const _id = 'frog';

  @override
  Future<Companion> read() async {
    final row =
        await (db.select(db.personalRecords)..where(
              (r) =>
                  r.namespace.equals(namespace) &
                  r.ownerId.equals(owner) &
                  r.entityTable.equals(_table) &
                  r.recordId.equals(_id),
            ))
            .getSingleOrNull();
    if (row == null) return const Companion();
    final data = jsonDecode(row.payload) as Map<String, dynamic>;
    return Companion(
      name: data['name'] as String,
      hat:
          Headwear.values.where((hat) => hat.name == data['hat']).firstOrNull ??
          Headwear.none,
    );
  }

  @override
  Future<void> write(Companion value) async {
    await db
        .into(db.personalRecords)
        .insertOnConflictUpdate(
          PersonalRecordsCompanion.insert(
            namespace: namespace,
            ownerId: owner,
            entityTable: _table,
            recordId: _id,
            payload: jsonEncode({'name': value.name, 'hat': value.hat.name}),
          ),
        );
  }
}
