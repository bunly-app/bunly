import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:uuid/validation.dart';

import '../../../core/database/app_database.dart';
import '../domain/note.dart';

String _idColumn(String table) => switch (table) {
  'profiles' => 'user_id',
  'notes' => 'id',
  'saved_grammar' || 'progress' => 'grammar_id',
  _ => throw const FormatException('Unknown personal record'),
};

const _fields = {
  'profiles': ['display_name', 'jlpt_level', 'goal', 'daily_minutes'],
  'notes': ['grammar_id', 'content'],
  'saved_grammar': <String>[],
  'progress': ['status'],
};

/// Only the six RPC arguments are sent. Local timestamps, owner and conflict
/// metadata never become part of the business payload.
class PersonalMutation {
  PersonalMutation.fromOutbox(SyncOutboxData op)
    : ownerId = op.ownerId,
      table = op.entityTable,
      recordId = op.recordId,
      operationId = op.operationId,
      base = op.baseRevision ?? (throw const FormatException('Missing base')),
      delete = op.operationType == 'delete' {
    final row = jsonDecode(op.payload);
    if (row is! Map<String, dynamic> ||
        row['user_id'] != op.ownerId ||
        row[_idColumn(table)] != recordId ||
        !UuidValidation.isValidUUID(fromString: operationId) ||
        base < 0 ||
        (!delete && op.operationType != 'upsert') ||
        delete != (row['deleted_at'] != null) ||
        (delete && table != 'notes' && table != 'saved_grammar')) {
      throw const FormatException('Invalid personal operation');
    }
    payload = Map.unmodifiable({
      if (!delete)
        for (final key in _fields[table]!) key: row[key],
    });
    if (payload.values.contains(null)) {
      throw const FormatException('Incomplete payload');
    }
  }

  final String ownerId, table, recordId, operationId;
  final int base;
  final bool delete;
  late final Map<String, dynamic> payload;

  Map<String, dynamic> get params => {
    'p_operation_id': operationId,
    'p_entity_table': table,
    'p_record_id': recordId,
    'p_base_revision': base,
    'p_delete': delete,
    'p_payload': payload,
  };
}

class PersonalSnapshot {
  PersonalSnapshot._(this.id, this.revision, this.record, this.deletedAt);
  final String id;
  final int revision;
  final Map<String, dynamic>? record;
  final DateTime? deletedAt;

  factory PersonalSnapshot.read(
    String table,
    String ownerId,
    Map<String, dynamic> row,
  ) {
    final id = row['record_id'];
    final revision = row['revision'];
    final record = row['server_record'];
    final deleted = row['deleted_at'];
    if (id is! String ||
        id.isEmpty ||
        revision is! int ||
        revision < 1 ||
        !row.containsKey('deleted_at') ||
        !row.containsKey('server_record') ||
        (table == 'profiles' && id != ownerId) ||
        (record == null && deleted == null)) {
      throw const FormatException('Invalid server snapshot');
    }
    final deletedAt = deleted == null
        ? null
        : DateTime.parse(deleted as String);
    if (record != null) {
      if (record is! Map<String, dynamic> ||
          record['user_id'] != ownerId ||
          record[_idColumn(table)] != id ||
          _fields[table]!.any(
            (key) => record[key] is! String && key != 'daily_minutes',
          ) ||
          (table == 'profiles' && record['daily_minutes'] is! int) ||
          (record['deleted_at'] == null
                  ? null
                  : DateTime.parse(record['deleted_at'] as String)) !=
              deletedAt) {
        throw const FormatException('Unexpected server record');
      }
      DateTime.parse(record['updated_at'] as String);
    }
    return PersonalSnapshot._(id, revision, record, deletedAt);
  }
}

enum PersonalStatus {
  applied,
  duplicateAck,
  conflict,
  operationMismatch,
  legacyReceiptUnverified,
}

class PersonalReply {
  PersonalReply._(this.status, [this.snapshot]);
  final PersonalStatus status;
  final PersonalSnapshot? snapshot;

  factory PersonalReply.fromRpc(
    PersonalMutation op,
    String ownerId,
    Map<String, dynamic> response,
  ) {
    final status = switch (response['status']) {
      'applied' => PersonalStatus.applied,
      'duplicate_ack' => PersonalStatus.duplicateAck,
      'conflict' => PersonalStatus.conflict,
      'operation_mismatch' => PersonalStatus.operationMismatch,
      'legacy_receipt_unverified' => PersonalStatus.legacyReceiptUnverified,
      _ => throw const FormatException('Unknown RPC result'),
    };
    if (status == PersonalStatus.operationMismatch ||
        status == PersonalStatus.legacyReceiptUnverified) {
      return PersonalReply._(status);
    }
    final conflict = status == PersonalStatus.conflict;
    final record = response[conflict ? 'server_record' : 'record'];
    if (conflict && response['current_revision'] == 0 && record == null) {
      return PersonalReply._(status);
    }
    if (!conflict &&
        (record is! Map<String, dynamic> ||
            response['revision'] != op.base + 1 ||
            (record['deleted_at'] != null) != op.delete ||
            op.payload.entries.any((e) => record[e.key] != e.value))) {
      throw const FormatException('Invalid acknowledgement');
    }
    return PersonalReply._(
      status,
      PersonalSnapshot.read(op.table, ownerId, {
        'record_id': op.recordId,
        'revision': response[conflict ? 'current_revision' : 'revision'],
        'server_record': record,
        'deleted_at': conflict ? response['deleted_at'] : record['deleted_at'],
      }),
    );
  }
}

abstract interface class LearningRemote {
  bool ownsSession(String ownerId);
  Future<PersonalReply> push(PersonalMutation op);
  Future<List<PersonalSnapshot>> fetch(
    String table,
    String ownerId, {
    String? recordId,
  });
}

class SupabaseLearningRemote implements LearningRemote {
  SupabaseLearningRemote(
    this.authClient, {
    required String url,
    required String key,
    required this.ownerId,
  }) : client = SupabaseClient(
         url,
         key,
         accessToken: () async {
           final session = authClient.auth.currentSession;
           if (session == null || session.user.id != ownerId) {
             throw StateError('Session owner changed');
           }
           // Capture the owner's token for this request, never a new user's token.
           return session.accessToken;
         },
       );
  final String ownerId;
  final SupabaseClient authClient;
  final SupabaseClient client;
  Future<void> dispose() => client.dispose();
  @override
  bool ownsSession(String ownerId) =>
      this.ownerId == ownerId &&
      authClient.auth.currentSession != null &&
      authClient.auth.currentUser?.id == ownerId;

  void _checkOwner(String owner) {
    if (!ownsSession(owner)) throw StateError('Session owner changed');
  }

  @override
  Future<PersonalReply> push(PersonalMutation op) async {
    _checkOwner(op.ownerId);
    // Seeded grammar keys are PostgreSQL UUIDs, not necessarily RFC v4.
    for (final id in [
      op.recordId,
      if (op.table == 'notes' && !op.delete) op.payload['grammar_id'],
    ]) {
      if (id is! String || !_uuid.hasMatch(id)) {
        throw const FormatException('Invalid record ID');
      }
    }
    final result = await client.rpc<Map<String, dynamic>>(
      'bunly_sync_personal_record',
      params: op.params,
    );
    _checkOwner(ownerId);
    return PersonalReply.fromRpc(op, ownerId, result);
  }

  static final _uuid = RegExp(r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$');

  @override
  Future<List<PersonalSnapshot>> fetch(
    String table,
    String ownerId, {
    String? recordId,
  }) async {
    const limit = 500;
    final result = <PersonalSnapshot>[];
    String? cursor;
    while (true) {
      _checkOwner(ownerId);
      final rows = await client.rpc<List<dynamic>>(
        'bunly_read_personal_records',
        params: {
          'p_entity_table': table,
          if (recordId != null)
            'p_record_id': recordId
          else
            'p_after_record_id': cursor,
          'p_limit': limit,
        },
      );
      _checkOwner(ownerId);
      for (final row in rows) {
        final snapshot = PersonalSnapshot.read(
          table,
          ownerId,
          row as Map<String, dynamic>,
        );
        if ((recordId != null && recordId != snapshot.id) ||
            (cursor != null && snapshot.id.compareTo(cursor) <= 0)) {
          throw const FormatException('Invalid record cursor');
        }
        result.add(snapshot);
        cursor = snapshot.id;
      }
      if (rows.length < limit || recordId != null) return result;
    }
  }
}

/// Independent records were processed but some requests need reconciliation.
class SyncReviewRequired extends StateError {
  SyncReviewRequired() : super('Có dữ liệu chờ cần đối chiếu.');
}

/// Sync personal records only. Practice attempts have their own worker.
class LearningSync {
  LearningSync(
    this.database,
    this.remote, {
    required this.namespace,
    required this.ownerId,
  });
  final AppDatabase database;
  final LearningRemote remote;
  final String namespace;
  final String ownerId;
  bool _active = true;
  Future<void>? _running;
  void stop() => _active = false;
  bool get _valid => _active && remote.ownsSession(ownerId);
  void _requireSession() {
    if (!_valid) {
      throw StateError(
        'Phiên đăng nhập đã thay đổi. Dữ liệu chờ vẫn được giữ trên máy.',
      );
    }
  }

  Future<void> run() {
    if (_running != null) return _running!;
    return _running = _run().whenComplete(() => _running = null);
  }

  /// Recheck immediately before discarding a local draft. If a different
  /// version is now current, replace only the comparison and ask again.
  Future<bool> verifyNoteChoice(NoteConflict shown) async {
    _requireSession();
    final latest = (await remote.fetch(
      'notes',
      ownerId,
      recordId: shown.noteId,
    )).single;
    _requireSession();
    if (latest.revision < shown.remoteRevision) {
      throw StateError('Stale snapshot');
    }
    if (latest.revision == shown.remoteRevision) {
      return (latest.deletedAt != null) == shown.remoteDeleted &&
          (latest.record?['content'] ?? '') == shown.remoteContent;
    }
    await database.transaction(() async {
      _requireSession();
      final op =
          await (database.select(database.syncOutbox)..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.entityTable.equals('notes') &
                    r.recordId.equals(shown.noteId) &
                    r.operationId.equals(shown.operationId) &
                    r.conflictPayload.isNotNull(),
              ))
              .getSingleOrNull();
      if (op == null) return;
      final prior = jsonDecode(op.conflictPayload!) as Map;
      if ((prior['current_revision'] ?? prior['revision']) !=
          shown.remoteRevision) {
        return;
      }
      await (database.update(
        database.syncOutbox,
      )..where((r) => r.sequence.equals(op.sequence))).write(
        SyncOutboxCompanion(conflictPayload: Value(_conflictJson(latest))),
      );
      _requireSession();
    });
    return false;
  }

  String _conflictJson(PersonalSnapshot snapshot) => jsonEncode({
    ...?snapshot.record,
    'current_revision': snapshot.revision,
    'deleted_at': snapshot.deletedAt?.toIso8601String(),
  });

  Future<void> _run() async {
    _requireSession();
    const m2Tables = ['profiles', 'notes', 'saved_grammar', 'progress'];
    // Snapshot means writes added during this run remain queued for the next run.
    final operations =
        await (database.select(database.syncOutbox)
              ..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.entityTable.isIn(m2Tables),
              )
              ..orderBy([(r) => OrderingTerm.asc(r.sequence)]))
            .get();
    // The old server exposes the same write RPC without request binding.
    // Require the new snapshot API before sending any operation.
    _requireSession();
    final profiles = await remote.fetch('profiles', ownerId);
    _requireSession();
    final blocked = {
      for (final op in operations)
        if (op.conflictPayload != null) (op.entityTable, op.recordId),
    };
    final seen = <String>{};
    final duplicates = {
      for (final op in operations)
        if (!seen.add(op.operationId.toLowerCase()))
          op.operationId.toLowerCase(),
    };
    var needsReview = false;
    var profileWritten = false;
    for (final original in operations) {
      final key = (original.entityTable, original.recordId);
      if (blocked.contains(key)) continue;
      _requireSession();
      // The preceding ACK can release this row and update its local metadata.
      final current = await _head(original);
      if (current == null ||
          current.sequence != original.sequence ||
          current.operationId != original.operationId ||
          current.conflictPayload != null) {
        blocked.add(key);
        continue;
      }
      try {
        if (duplicates.contains(current.operationId.toLowerCase()) ||
            current.lastError != null) {
          throw const FormatException('Unverified operation');
        }
        var op = await _prepare(current, profiles);
        while (true) {
          _requireSession();
          final reply = await remote.push(PersonalMutation.fromOutbox(op));
          _requireSession();
          final replacement = await _retryConflict(op, reply);
          if (replacement != null) {
            op = await _prepare(replacement, profiles);
            continue;
          }
          final accepted = await _receive(op, reply);
          if (!accepted) {
            blocked.add(key);
            if (reply.status != PersonalStatus.conflict ||
                op.entityTable != 'notes' ||
                reply.snapshot == null) {
              needsReview = true;
            }
          } else if (op.entityTable == 'profiles') {
            profileWritten = true;
          }
          break;
        }
      } on FormatException {
        blocked.add(key);
        needsReview = true;
      } on PostgrestException catch (error) {
        if (!{'22023', '22P02', '23503', '23514'}.contains(error.code)) rethrow;
        blocked.add(key);
        needsReview = true;
      }
    }
    for (final table in m2Tables) {
      _requireSession();
      final rows = table == 'profiles' && !profileWritten
          ? profiles
          : await remote.fetch(table, ownerId);
      _requireSession();
      await _pull(table, rows);
    }
    if (needsReview) throw SyncReviewRequired();
  }

  // Freeze the request before I/O. A crash after this transaction means the
  // outcome is unknown, so the next run must reuse all six arguments.
  Future<SyncOutboxData> _prepare(
    SyncOutboxData op,
    List<PersonalSnapshot> profiles,
  ) => database.transaction(() async {
    _requireSession();
    final head = await _head(op);
    if (head != op) throw const FormatException('Out of order');
    PersonalMutation.fromOutbox(op);
    final data = jsonDecode(op.payload) as Map<String, dynamic>;
    // v1/v2 lack request IDs. An unmarked v3 row may have gone through
    // either a legacy upsert or an RPC. Never guess its original base.
    if (data['_queue_version'] != 1 ||
        data.containsKey('_after') ||
        op.attempts < 0) {
      throw const FormatException('Unverified queue history');
    }
    var base = op.baseRevision!;
    if (op.entityTable == 'profiles' && base == 0) {
      if (!_signupProfile(profiles) || op.attempts != 0) {
        throw const FormatException('Unknown profile base');
      }
      base = profiles.single.revision;
    }
    final prepared = op.copyWith(
      baseRevision: Value(base),
      attempts: op.attempts + 1,
    );
    await (database.update(
      database.syncOutbox,
    )..where((r) => _matches(r, op))).write(
      SyncOutboxCompanion(
        baseRevision: Value(base),
        attempts: Value(prepared.attempts),
      ),
    );
    _requireSession();
    return prepared;
  });

  Future<SyncOutboxData?> _head(SyncOutboxData op) =>
      (database.select(database.syncOutbox)
            ..where(
              (r) =>
                  r.namespace.equals(namespace) &
                  r.ownerId.equals(ownerId) &
                  r.entityTable.equals(op.entityTable) &
                  r.recordId.equals(op.recordId),
            )
            ..orderBy([(r) => OrderingTerm.asc(r.sequence)])
            ..limit(1))
          .getSingleOrNull();

  // Only an explicit conflict permits a new operation. Single-field changes
  // represent the entire intent. Profiles require evidence for each field.
  Future<SyncOutboxData?> _retryConflict(
    SyncOutboxData op,
    PersonalReply reply,
  ) async {
    final snapshot = reply.snapshot;
    if (reply.status != PersonalStatus.conflict ||
        op.entityTable == 'notes' ||
        snapshot == null ||
        snapshot.revision <= op.baseRevision!) {
      return null;
    }
    final data = jsonDecode(op.payload) as Map<String, dynamic>;
    if (data.containsKey('_retry_of')) return null;
    if (op.entityTable == 'profiles' && !_mergeProfile(data, snapshot.record)) {
      return null;
    }
    data['_retry_of'] = op.operationId;
    final retry = op.copyWith(
      operationId: const Uuid().v4(),
      attempts: 0,
      baseRevision: Value(snapshot.revision),
      payload: jsonEncode(data),
    );
    return database.transaction(() async {
      _requireSession();
      if (await _head(op) != op) throw StateError('Pending operation changed');
      await (database.update(
        database.syncOutbox,
      )..where((r) => _matches(r, op))).write(
        SyncOutboxCompanion(
          operationId: Value(retry.operationId),
          attempts: const Value(0),
          baseRevision: Value(snapshot.revision),
          payload: Value(retry.payload),
        ),
      );
      _requireSession();
      return retry;
    });
  }

  bool _mergeProfile(Map<String, dynamic> data, Map<String, dynamic>? server) {
    final changed = data['_changed'];
    if (server == null ||
        changed is! List ||
        (changed.isEmpty && !data.containsKey('_after')) ||
        !changed.every(_fields['profiles']!.contains)) {
      return false;
    }
    for (final key in _fields['profiles']!) {
      if (!changed.contains(key)) data[key] = server[key];
    }
    return true;
  }

  bool _signupProfile(List<PersonalSnapshot> rows) {
    if (rows.length != 1) return false;
    final profile = rows.single;
    return profile.id == ownerId &&
        profile.revision == 1 &&
        profile.deletedAt == null &&
        (profile.record?['display_name'] == '' &&
            profile.record?['jlpt_level'] == 'N5' &&
            profile.record?['goal'] == '' &&
            profile.record?['daily_minutes'] == 15);
  }

  Expression<bool> _matches($SyncOutboxTable r, SyncOutboxData op) =>
      r.sequence.equals(op.sequence) &
      r.namespace.equals(namespace) &
      r.ownerId.equals(ownerId) &
      r.entityTable.equals(op.entityTable) &
      r.recordId.equals(op.recordId) &
      r.operationId.equals(op.operationId) &
      r.operationType.equals(op.operationType) &
      r.payload.equals(op.payload) &
      r.conflictPayload.isNull();

  Future<SyncOutboxData?> _current(SyncOutboxData op) => (database.select(
    database.syncOutbox,
  )..where((r) => _matches(r, op))).getSingleOrNull();

  Future<bool> _receive(
    SyncOutboxData op,
    PersonalReply reply,
  ) => database.transaction(() async {
    _requireSession();
    if (await _current(op) != op) throw StateError('Pending operation changed');
    final snapshot = reply.snapshot;
    switch (reply.status) {
      case PersonalStatus.conflict:
      case PersonalStatus.operationMismatch:
      case PersonalStatus.legacyReceiptUnverified:
        final noteConflict =
            op.entityTable == 'notes' &&
            reply.status == PersonalStatus.conflict &&
            snapshot != null;
        await (database.update(
          database.syncOutbox,
        )..where((r) => _matches(r, op))).write(
          SyncOutboxCompanion(
            lastError: Value(reply.status.name),
            // Keep the flat format consumed by watchNoteConflicts.
            conflictPayload: noteConflict
                ? Value(_conflictJson(snapshot))
                : const Value.absent(),
          ),
        );
        _requireSession();
        return false;
      case PersonalStatus.applied:
      case PersonalStatus.duplicateAck:
        final revision = snapshot!.revision;
        // Update metadata only. The user may have edited during the request.
        if (op.entityTable == 'notes') {
          await (database.update(database.localNotes)..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.noteId.equals(op.recordId) &
                    r.serverRevision.isSmallerThanValue(revision),
              ))
              .write(LocalNotesCompanion(serverRevision: Value(revision)));
        } else {
          await (database.update(database.personalRecords)..where(
                (r) =>
                    r.namespace.equals(namespace) &
                    r.ownerId.equals(ownerId) &
                    r.entityTable.equals(op.entityTable) &
                    r.recordId.equals(op.recordId) &
                    r.serverRevision.isSmallerThanValue(revision),
              ))
              .write(PersonalRecordsCompanion(serverRevision: Value(revision)));
        }
        await (database.delete(
          database.syncOutbox,
        )..where((r) => _matches(r, op))).go();
        // Release exactly one proven successor in the same transaction as
        // the acknowledgement. A legacy, malformed or sent row stays intact.
        final next = await _head(op);
        if (next != null &&
            next.sequence > op.sequence &&
            next.attempts == 0 &&
            next.operationId != op.operationId &&
            next.lastError == null &&
            next.conflictPayload == null) {
          await _releaseNext(op, next, snapshot);
        }
        _requireSession();
        return true;
    }
  });

  Future<void> _releaseNext(
    SyncOutboxData op,
    SyncOutboxData next,
    PersonalSnapshot snapshot,
  ) async {
    late final Map<String, dynamic> data;
    try {
      PersonalMutation.fromOutbox(next);
      data = jsonDecode(next.payload) as Map<String, dynamic>;
    } on FormatException {
      return;
    }
    if (data['_queue_version'] != 1 || data['_after'] != op.sequence) return;
    if (op.entityTable == 'profiles' && !_mergeProfile(data, snapshot.record)) {
      return;
    }
    data.remove('_after');
    await (database.update(
      database.syncOutbox,
    )..where((r) => _matches(r, next))).write(
      SyncOutboxCompanion(
        baseRevision: Value(snapshot.revision),
        payload: Value(jsonEncode(data)),
      ),
    );
  }

  Future<void> _pull(String table, List<PersonalSnapshot> rows) =>
      database.transaction(() async {
        _requireSession();
        final pending =
            await (database.select(database.syncOutbox)..where(
                  (r) =>
                      r.namespace.equals(namespace) &
                      r.ownerId.equals(ownerId) &
                      r.entityTable.equals(table),
                ))
                .get();
        final protectedIds = pending.map((r) => r.recordId).toSet();
        for (final snapshot in rows) {
          _requireSession();
          final id = snapshot.id;
          if (protectedIds.contains(id)) continue;
          final row = snapshot.record;
          final revision = snapshot.revision;
          if (table == 'notes') {
            final notes = database.localNotes;
            if (row == null) {
              // A hard-deleted legacy row has no content or grammar to insert.
              await (database.update(notes)..where(
                    (r) =>
                        r.namespace.equals(namespace) &
                        r.ownerId.equals(ownerId) &
                        r.noteId.equals(id) &
                        r.serverRevision.isSmallerOrEqualValue(revision),
                  ))
                  .write(
                    LocalNotesCompanion(
                      deletedAt: Value(snapshot.deletedAt),
                      serverRevision: Value(revision),
                    ),
                  );
              continue;
            }
            final entry = LocalNotesCompanion.insert(
              namespace: namespace,
              ownerId: ownerId,
              noteId: id,
              grammarId: row['grammar_id'] as String,
              content: row['content'] as String,
              updatedAt: DateTime.parse(row['updated_at'] as String),
              deletedAt: Value(snapshot.deletedAt),
              serverRevision: Value(revision),
            );
            await database
                .into(notes)
                .insert(
                  entry,
                  onConflict: DoUpdate(
                    (_) => entry,
                    where: (r) =>
                        r.serverRevision.isSmallerOrEqualValue(revision),
                  ),
                );
          } else {
            if (row == null && table != 'saved_grammar') {
              throw StateError('Missing personal record');
            }
            final entry = PersonalRecordsCompanion.insert(
              namespace: namespace,
              ownerId: ownerId,
              entityTable: table,
              recordId: id,
              payload: jsonEncode(
                row ??
                    {
                      'user_id': ownerId,
                      'grammar_id': id,
                      'deleted_at': snapshot.deletedAt!.toIso8601String(),
                    },
              ),
              serverRevision: Value(revision),
            );
            await database
                .into(database.personalRecords)
                .insert(
                  entry,
                  onConflict: DoUpdate(
                    (_) => entry,
                    where: (r) =>
                        r.serverRevision.isSmallerOrEqualValue(revision),
                  ),
                );
          }
        }
        _requireSession();
      });
}
