import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/learning_repository.dart';
import '../domain/note.dart';
import '../domain/personal_repository.dart';

class LocalLearningRepository
    implements LearningRepository, PersonalRepository {
  LocalLearningRepository(
    this.database, {
    required this.namespace,
    required this.ownerId,
    required this.queueRemote,
  });
  static const Uuid _uuid = Uuid();
  final AppDatabase database;
  final String namespace;
  final String ownerId;
  final bool queueRemote;

  @override
  Stream<List<Note>> watchNotes(String grammarId) => _watchNotes(grammarId);

  @override
  Stream<List<Note>> watchAllNotes() => _watchNotes(null);

  Stream<List<Note>> _watchNotes(String? grammarId) =>
      (database.select(database.localNotes)
            ..where(
              (t) =>
                  t.namespace.equals(namespace) &
                  t.ownerId.equals(ownerId) &
                  (grammarId == null
                      ? const Constant(true)
                      : t.grammarId.equals(grammarId)) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .watch()
          .map(
            (rows) => rows
                .map(
                  (row) => Note(
                    id: row.noteId,
                    grammarId: row.grammarId,
                    content: row.content,
                    updatedAt: row.updatedAt,
                  ),
                )
                .toList(),
          );

  @override
  Future<void> saveNote(Note note) => database.transaction(() async {
    final existing =
        await (database.select(database.localNotes)..where(
              (t) =>
                  t.namespace.equals(namespace) &
                  t.ownerId.equals(ownerId) &
                  t.noteId.equals(note.id),
            ))
            .getSingleOrNull();
    final pendingRows =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.namespace.equals(namespace) &
                    t.ownerId.equals(ownerId) &
                    t.entityTable.equals('notes') &
                    t.recordId.equals(note.id),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
            .get();

    String? baseContent;
    if (pendingRows.isNotEmpty) {
      try {
        final firstPayload =
            jsonDecode(pendingRows.first.payload) as Map<String, dynamic>;
        baseContent = firstPayload['base_content'] as String?;
      } catch (_) {}
    } else if (existing != null && existing.serverRevision > 0) {
      baseContent = existing.content;
    }

    final baseRevision = existing?.serverRevision ?? 0;

    await database
        .into(database.localNotes)
        .insertOnConflictUpdate(
          LocalNotesCompanion.insert(
            namespace: namespace,
            ownerId: ownerId,
            noteId: note.id,
            grammarId: note.grammarId,
            content: note.content,
            updatedAt: note.updatedAt,
            deletedAt: const Value(null),
            serverRevision: Value(baseRevision),
          ),
        );
    await _enqueue('notes', note.id, {
      'id': note.id,
      'user_id': ownerId,
      'grammar_id': note.grammarId,
      'content': note.content,
      'updated_at': note.updatedAt.toUtc().toIso8601String(),
      'deleted_at': null,
      if (baseContent != null) 'base_content': baseContent,
    }, baseRevision: baseRevision);
  });

  Stream<List<NoteConflict>> watchNoteConflicts() {
    // Observe later edits too, even when only the head carries a conflict.
    final query = database.select(database.syncOutbox)
      ..where(
        (t) =>
            t.namespace.equals(namespace) &
            t.ownerId.equals(ownerId) &
            t.entityTable.equals('notes'),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.sequence)]);
    return query.watch().asyncMap((rows) async {
      final ids = rows
          .where((r) => r.conflictPayload != null)
          .map((r) => r.recordId)
          .toSet();
      if (ids.isEmpty) return const <NoteConflict>[];
      final notes =
          await (database.select(database.localNotes)..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.noteId.isIn(ids),
              ))
              .get();
      final local = {for (final note in notes) note.noteId: note};
      return List<NoteConflict>.unmodifiable([
        for (final id in ids.toList().reversed)
          _conflict(rows.where((r) => r.recordId == id).toList(), local[id]),
      ]);
    });
  }

  NoteConflict _conflict(List<SyncOutboxData> rows, LocalNote? local) {
    if (local == null ||
        rows.isEmpty ||
        rows.first.conflictPayload == null ||
        rows.skip(1).any((r) => r.conflictPayload != null || r.attempts != 0)) {
      throw StateError('Cần đối chiếu hàng đợi ghi chú.');
    }
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final data = jsonDecode(row.payload) as Map;
      if (data['user_id'] != ownerId ||
          data['id'] != row.recordId ||
          (index > 0 &&
              (data['_after'] != rows[index - 1].sequence ||
                  data['_queue_version'] != 1))) {
        throw const FormatException('Unverified note history');
      }
    }
    final head = rows.first;
    final remote = jsonDecode(head.conflictPayload!) as Map<String, dynamic>;
    final revision = remote['current_revision'] ?? remote['revision'];
    final deleted = remote['deleted_at'] != null;
    if (revision is! int ||
        revision < 1 ||
        head.operationId.isEmpty ||
        (remote['user_id'] != null && remote['user_id'] != ownerId) ||
        (remote['id'] != null && remote['id'] != head.recordId) ||
        (!deleted &&
            (remote['id'] != head.recordId ||
                remote['user_id'] != ownerId ||
                remote['grammar_id'] is! String ||
                remote['content'] is! String))) {
      throw const FormatException('Invalid conflict snapshot');
    }
    final remoteTime = DateTime.parse(
      (remote['deleted_at'] ?? remote['updated_at']) as String,
    );
    return NoteConflict(
      noteId: head.recordId,
      grammarId: local.grammarId,
      localContent: local.content,
      localUpdatedAt: local.updatedAt.toUtc(),
      remoteContent: remote['content'] as String? ?? '',
      remoteUpdatedAt: remoteTime.toUtc(),
      remoteRevision: revision,
      operationId: head.operationId,
      pendingThrough: rows.last.sequence,
      localDeleted: local.deletedAt != null,
      remoteDeleted: deleted,
    );
  }

  Future<void> resolveNoteConflict(
    String noteId, {
    required bool keepLocal,
    required NoteConflict expected,
  }) => database.transaction(() async {
    Expression<bool> matches($SyncOutboxTable r) =>
        r.namespace.equals(namespace) &
        r.ownerId.equals(ownerId) &
        r.entityTable.equals('notes') &
        r.recordId.equals(noteId);
    final rows =
        await (database.select(database.syncOutbox)
              ..where(matches)
              ..orderBy([(r) => OrderingTerm.asc(r.sequence)]))
            .get();
    final note =
        await (database.select(database.localNotes)..where(
              (r) =>
                  r.namespace.equals(namespace) &
                  r.ownerId.equals(ownerId) &
                  r.noteId.equals(noteId),
            ))
            .getSingleOrNull();
    if (!expected.sameVersion(_conflict(rows, note))) {
      throw StateError('Ghi chú đã thay đổi. Hãy xem lại hai bản.');
    }
    final remote =
        jsonDecode(rows.first.conflictPayload!) as Map<String, dynamic>;
    await (database.delete(database.syncOutbox)..where(
          (r) =>
              matches(r) &
              r.sequence.isSmallerOrEqualValue(expected.pendingThrough),
        ))
        .go();
    final revision = expected.remoteRevision;
    final now = DateTime.now().toUtc();
    final deletedOnServer = expected.remoteDeleted;
    final sendLocal = keepLocal && !deletedOnServer;
    final deleting = sendLocal && expected.localDeleted;
    final deletedAt = deletedOnServer
        ? expected.remoteUpdatedAt
        : deleting
        ? now
        : null;
    final grammar = sendLocal
        ? expected.grammarId
        : (remote['grammar_id'] as String? ?? expected.grammarId);
    final content = sendLocal ? expected.localContent : expected.remoteContent;
    final updated = sendLocal ? now : expected.remoteUpdatedAt;
    await database
        .into(database.localNotes)
        .insertOnConflictUpdate(
          LocalNotesCompanion.insert(
            namespace: namespace,
            ownerId: ownerId,
            noteId: noteId,
            grammarId: grammar,
            content: content,
            updatedAt: updated,
            deletedAt: Value(deletedAt),
            serverRevision: Value(revision),
          ),
        );
    if (sendLocal) {
      await _enqueue(
        'notes',
        noteId,
        {
          'id': noteId,
          'user_id': ownerId,
          'grammar_id': grammar,
          'content': content,
          'updated_at': now.toIso8601String(),
          'deleted_at': deletedAt?.toIso8601String(),
        },
        baseRevision: revision,
        operationType: deleting ? 'delete' : 'upsert',
      );
    } else if (keepLocal && deletedOnServer && !expected.localDeleted) {
      // A deleted ID is terminal. Only an explicit "save as new" creates a copy.
      await saveNote(
        Note(
          id: _uuid.v4(),
          grammarId: expected.grammarId,
          content: expected.localContent,
          updatedAt: now,
        ),
      );
    }
  });

  Future<void> simulateNoteConflict(Note note, {String? remoteContent}) =>
      database.transaction(() async {
        final nowUtc = DateTime.now().toUtc();
        final simulatedRemote = {
          'id': note.id,
          'user_id': ownerId,
          'grammar_id': note.grammarId,
          'content':
              remoteContent ??
              '${note.content}\n[Bản cập nhật từ thiết bị thứ 2 trên Cloud]',
          'updated_at': nowUtc
              .add(const Duration(minutes: 2))
              .toIso8601String(),
          'revision': 2,
        };
        await (database.delete(database.syncOutbox)..where(
              (t) =>
                  t.namespace.equals(namespace) &
                  t.ownerId.equals(ownerId) &
                  t.entityTable.equals('notes') &
                  t.recordId.equals(note.id),
            ))
            .go();
        await database
            .into(database.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                namespace: namespace,
                ownerId: ownerId,
                recordId: note.id,
                operationId: Value(_uuid.v4()),
                baseRevision: const Value(1),
                operationType: const Value('upsert'),
                lastError: const Value('conflict'),
                conflictPayload: Value(jsonEncode(simulatedRemote)),
                createdAt: Value(nowUtc),
                payload: jsonEncode({
                  'id': note.id,
                  'user_id': ownerId,
                  'grammar_id': note.grammarId,
                  'content': note.content,
                  'updated_at': note.updatedAt.toUtc().toIso8601String(),
                  'deleted_at': null,
                  'base_content': note.content,
                }),
              ),
            );
      });

  Future<void> _write(
    String table,
    String id,
    Map<String, dynamic> payload, {
    String operationType = 'upsert',
  }) => database.transaction(() async {
    final existing =
        await (database.select(database.personalRecords)..where(
              (t) =>
                  t.namespace.equals(namespace) &
                  t.ownerId.equals(ownerId) &
                  t.entityTable.equals(table) &
                  t.recordId.equals(id),
            ))
            .getSingleOrNull();
    final baseRevision = existing?.serverRevision ?? 0;
    final previous = table == 'profiles' && existing != null
        ? jsonDecode(existing.payload) as Map
        : null;

    await database
        .into(database.personalRecords)
        .insertOnConflictUpdate(
          PersonalRecordsCompanion.insert(
            namespace: namespace,
            ownerId: ownerId,
            entityTable: table,
            recordId: id,
            payload: jsonEncode(payload),
            serverRevision: Value(baseRevision),
          ),
        );
    await _enqueue(
      table,
      id,
      {
        ...payload,
        if (previous != null)
          '_changed': [
            for (final key in [
              'display_name',
              'jlpt_level',
              'daily_minutes',
              'goal',
            ])
              if (previous[key] != payload[key]) key,
          ],
      },
      baseRevision: baseRevision,
      operationType: operationType,
    );
  });

  Future<void> _enqueue(
    String table,
    String id,
    Map<String, dynamic> payload, {
    required int baseRevision,
    String operationType = 'upsert',
  }) async {
    if (!queueRemote) return;
    // Keep the predecessor on disk, including edits queued during a request.
    // Local-only keys are excluded by PersonalMutation's RPC allowlist.
    final tail =
        await (database.select(database.syncOutbox)
              ..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.entityTable.equals(table) &
                    r.recordId.equals(id),
              )
              ..orderBy([(r) => OrderingTerm.desc(r.sequence)])
              ..limit(1))
            .getSingleOrNull();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            namespace: namespace,
            ownerId: ownerId,
            recordId: id,
            entityTable: Value(table),
            operationId: Value(_uuid.v4()),
            baseRevision: Value(baseRevision),
            operationType: Value(operationType),
            createdAt: Value(DateTime.now().toUtc()),
            payload: jsonEncode({
              ...payload,
              '_queue_version': 1,
              if (tail != null) '_after': tail.sequence,
            }),
          ),
        );
  }

  Stream<List<PersonalRecord>> _records(String table) =>
      (database.select(database.personalRecords)..where(
            (r) =>
                r.namespace.equals(namespace) &
                r.ownerId.equals(ownerId) &
                r.entityTable.equals(table),
          ))
          .watch();

  @override
  Stream<UserProfile> watchProfile() => _records('profiles').map((rows) {
    if (rows.isEmpty) return const UserProfile();
    final p = jsonDecode(rows.first.payload) as Map<String, dynamic>;
    return UserProfile(
      displayName: p['display_name'] as String,
      level: p['jlpt_level'] as String,
      goal: p['goal'] as String,
      dailyMinutes: p['daily_minutes'] as int,
    );
  });

  @override
  Future<void> saveProfile(UserProfile profile) => _write('profiles', ownerId, {
    'user_id': ownerId,
    'display_name': profile.displayName,
    'jlpt_level': profile.level,
    'goal': profile.goal,
    'daily_minutes': profile.dailyMinutes,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });

  @override
  Stream<LearningSummary> watchSummary() =>
      (database.select(database.personalRecords)..where(
            (r) => r.namespace.equals(namespace) & r.ownerId.equals(ownerId),
          ))
          .watch()
          .map((rows) {
            final saved = <String>{};
            final statuses = <String, LearningStatus>{};
            for (final row in rows) {
              final p = jsonDecode(row.payload) as Map<String, dynamic>;
              if (row.entityTable == 'saved_grammar' &&
                  p['deleted_at'] == null) {
                saved.add(row.recordId);
              }
              if (row.entityTable == 'progress') {
                statuses[row.recordId] = LearningStatus.parse(
                  p['status'] as String?,
                );
              }
            }
            return LearningSummary(saved, statuses);
          });

  @override
  Future<void> setSaved(String grammarId, bool saved) =>
      _write('saved_grammar', grammarId, {
        'user_id': ownerId,
        'grammar_id': grammarId,
        'deleted_at': saved ? null : DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, operationType: saved ? 'upsert' : 'delete');

  @override
  Future<void> setStatus(String grammarId, LearningStatus status) =>
      _write('progress', grammarId, {
        'user_id': ownerId,
        'grammar_id': grammarId,
        'status': status.value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

  @override
  Future<void> deleteNote(String noteId) => database.transaction(() async {
    final query = database.select(database.localNotes)
      ..where(
        (r) =>
            r.namespace.equals(namespace) &
            r.ownerId.equals(ownerId) &
            r.noteId.equals(noteId),
      );
    final note = await query.getSingleOrNull();
    if (note == null) return;
    final now = DateTime.now().toUtc();
    await (database.update(database.localNotes)..where(
          (r) =>
              r.namespace.equals(namespace) &
              r.ownerId.equals(ownerId) &
              r.noteId.equals(noteId),
        ))
        .write(
          LocalNotesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
    await _enqueue(
      'notes',
      noteId,
      {
        'id': noteId,
        'user_id': ownerId,
        'grammar_id': note.grammarId,
        'content': note.content,
        'updated_at': now.toIso8601String(),
        'deleted_at': now.toIso8601String(),
      },
      baseRevision: note.serverRevision,
      operationType: 'delete',
    );
  });
}
