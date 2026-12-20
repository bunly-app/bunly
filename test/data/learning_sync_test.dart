import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/learning/data/learning_sync.dart';
import 'package:bunly/features/learning/data/local_learning_repository.dart';
import 'package:bunly/features/learning/domain/note.dart';
import 'package:bunly/features/learning/domain/personal_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class ControlledRemote implements LearningRemote {
  String user = 'A';
  bool offline = false;
  bool failAfterCommit = false;
  Future<void> Function()? duringUpsert;
  Future<void> Function()? duringFetch;
  final requests = <PersonalMutation>[];
  final receipts = <String, Map<String, dynamic>>{};
  final rows = <String, Map<String, Map<String, dynamic>>>{};
  int calls = 0;
  String? rejection;
  String? failFetch;

  @override
  bool ownsSession(String ownerId) => user == ownerId;

  @override
  Future<PersonalReply> push(PersonalMutation op) async {
    if (offline) throw StateError('offline');
    requests.add(op);
    PersonalReply reply(Map<String, dynamic> response) =>
        PersonalReply.fromRpc(op, user, response);
    if (rejection != null) return reply({'status': rejection});
    final receipt = receipts[op.operationId];
    if (receipt != null) {
      calls++;
      return reply({...receipt, 'status': 'duplicate_ack'});
    }
    final table = rows.putIfAbsent(op.table, () => {});
    final current = table[op.recordId];
    final revision = current == null ? 0 : current['revision'] as int? ?? 1;
    if (revision != op.base ||
        (op.table == 'notes' && current?['deleted_at'] != null)) {
      return reply({
        'status': 'conflict',
        'current_revision': revision,
        'server_record': current,
        'deleted_at': current?['deleted_at'],
      });
    }
    calls++;
    final row = table[op.recordId] = {
      ...?current,
      'user_id': user,
      if (op.table == 'notes') 'id': op.recordId,
      if (op.table == 'progress' || op.table == 'saved_grammar')
        'grammar_id': op.recordId,
      ...op.payload,
      'updated_at': '2026-01-01T00:00:00Z',
      'deleted_at': op.delete ? '2026-01-01T00:00:00Z' : null,
      'revision': revision + 1,
    };
    final response = receipts[op.operationId] = {
      'status': 'applied',
      'record': Map.of(row),
      'revision': revision + 1,
    };
    final result = reply(response);
    await duringUpsert?.call();
    if (failAfterCommit) throw TimeoutException('response lost after commit');
    return result;
  }

  @override
  Future<List<PersonalSnapshot>> fetch(
    String table,
    String ownerId, {
    String? recordId,
  }) async {
    if (offline || table == failFetch) throw StateError('offline');
    final snapshots = [
      for (final entry
          in rows[table]?.entries ??
              const <MapEntry<String, Map<String, dynamic>>>[])
        if (recordId == null || recordId == entry.key)
          PersonalSnapshot.read(table, ownerId, {
            'record_id': entry.key,
            'revision': entry.value['revision'] ?? 1,
            'deleted_at': entry.value['deleted_at'],
            'server_record': Map.of(entry.value),
          }),
    ];
    await duringFetch?.call();
    return snapshots;
  }
}

void main() {
  late AppDatabase db;
  late LocalLearningRepository repository;
  late ControlledRemote remote;
  late LearningSync sync;
  Note note(String content) => Note(
    id: 'n',
    grammarId: 'g',
    content: content,
    updatedAt: DateTime.utc(2026),
  );
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = LocalLearningRepository(
      db,
      namespace: 'test',
      ownerId: 'A',
      queueRemote: true,
    );
    remote = ControlledRemote();
    sync = LearningSync(db, remote, namespace: 'test', ownerId: 'A');
  });
  tearDown(() async => db.close());

  test(
    'saved/profile/status persist, duplicate saves do not duplicate records; owner is isolated',
    () async {
      await repository.setSaved('g', true);
      await repository.setSaved('g', true);
      await repository.setStatus('g', LearningStatus.review);
      await UpdateLearning(
        repository,
      ).saveProfile(const UserProfile(displayName: ' Hoàng ', goal: ' N4 '));
      expect((await repository.watchSummary().first).saved, {'g'});
      expect(
        (await repository.watchSummary().first).statusOf('g'),
        LearningStatus.review,
      );
      expect((await repository.watchProfile().first).displayName, 'Hoàng');
      final other = LocalLearningRepository(
        db,
        namespace: 'test',
        ownerId: 'B',
        queueRemote: true,
      );
      expect((await other.watchSummary().first).saved, isEmpty);
      expect((await other.watchProfile().first).displayName, isEmpty);
      await repository.setSaved('g', false);
      expect((await repository.watchSummary().first).saved, isEmpty);
    },
  );
  test('invalid profile does not write or enqueue', () async {
    expect(
      () => UpdateLearning(
        repository,
      ).saveProfile(const UserProfile(dailyMinutes: 0)),
      throwsFormatException,
    );
    expect(await db.select(db.syncOutbox).get(), isEmpty);
  });
  test('personal record rolls back if outbox insert fails', () async {
    await db.customStatement(
      "CREATE TRIGGER fail_personal_outbox BEFORE INSERT ON sync_outbox BEGIN SELECT RAISE(ABORT, 'fail'); END;",
    );
    await expectLater(repository.setSaved('g', true), throwsA(anything));
    expect((await repository.watchSummary().first).saved, isEmpty);
  });
  test('deleting another owners note does not create an operation', () async {
    await repository.saveNote(note('private'));
    final other = LocalLearningRepository(
      db,
      namespace: 'test',
      ownerId: 'B',
      queueRemote: true,
    );
    await other.deleteNote('n');
    expect((await repository.watchNotes('g').first).single.content, 'private');
    expect((await db.select(db.syncOutbox).get()).length, 1);
  });
  test(
    'offline preserves queue; retry after remote commit is idempotent and pulls tombstones',
    () async {
      await repository.saveNote(note('old'));
      remote.offline = true;
      await expectLater(sync.run(), throwsStateError);
      expect(await db.select(db.syncOutbox).get(), hasLength(1));
      remote.offline = false;
      remote.failAfterCommit = true;
      await expectLater(sync.run(), throwsA(isA<TimeoutException>()));
      expect(await db.select(db.syncOutbox).get(), hasLength(1));
      remote.failAfterCommit = false;
      await LearningSync(db, remote, namespace: 'test', ownerId: 'A').run();
      expect(remote.requests, hasLength(2));
      expect(remote.requests.last.params, remote.requests.first.params);
      expect(remote.rows['notes']!['n']!['revision'], 1);
      expect(remote.rows['notes'], hasLength(1));
      expect(await db.select(db.syncOutbox).get(), isEmpty);
      await repository.saveNote(note('edited'));
      await repository.deleteNote('n');
      expect(await repository.watchNotes('g').first, isEmpty);
      await sync.run();
      expect(remote.rows['notes']!['n']!['deleted_at'], isNotNull);
      expect(remote.requests.last.payload, isEmpty);
      expect(remote.requests.last.delete, isTrue);
      expect(remote.requests.last.base, 2);
      expect((await db.select(db.localNotes).getSingle()).serverRevision, 3);
      expect(await repository.watchNotes('g').first, isEmpty);
    },
  );
  test(
    'old acknowledgment never removes a newer local edit; pull protects pending edit',
    () async {
      await repository.saveNote(note('old'));
      remote.duringUpsert = () async {
        remote.duringUpsert = null;
        await repository.saveNote(note('new'));
      };
      await sync.run();
      expect((await repository.watchNotes('g').first).single.content, 'new');
      final pending = await db.select(db.syncOutbox).get();
      expect(pending, hasLength(1));
      expect((jsonDecode(pending.single.payload) as Map)['content'], 'new');
      await sync.run();
      expect(remote.rows['notes']!['n']!['content'], 'new');
    },
  );
  test('edit during pull wins over stale server response', () async {
    await repository.saveNote(note('old'));
    await sync.run();
    remote.duringFetch = () async {
      remote.duringFetch = null;
      await repository.saveNote(note('new'));
    };
    await sync.run();
    expect((await repository.watchNotes('g').first).single.content, 'new');
    expect(await db.select(db.syncOutbox).get(), hasLength(1));
  });
  test(
    'session switch during request preserves queue and prevents subsequent sends',
    () async {
      await repository.saveNote(note('A only'));
      await repository.setSaved('g', true);
      remote.duringUpsert = () async => remote.user = 'B';
      await expectLater(sync.run(), throwsStateError);
      expect(remote.calls, 1);
      expect(await db.select(db.syncOutbox).get(), hasLength(2));
      await expectLater(sync.run(), throwsStateError);
      expect(remote.calls, 1);
    },
  );
  test(
    'overlapping runs share one request; stopped worker does not send',
    () async {
      await repository.saveNote(note('one'));
      final gate = Completer<void>();
      remote.duringUpsert = () => gate.future;
      final first = sync.run();
      final second = sync.run();
      gate.complete();
      await Future.wait([first, second]);
      expect(remote.calls, 1);
      sync.stop();
      await expectLater(sync.run(), throwsStateError);
    },
  );
  test(
    'disk reopen replays only the frozen head and drains an offline chain in order',
    () async {
      await db.close();
      final dir = await Directory.systemTemp.createTemp('bunly-outbox-');
      final file = File('${dir.path}/queue.sqlite');
      void reopen() {
        db = AppDatabase(NativeDatabase(file));
        repository = LocalLearningRepository(
          db,
          namespace: 'test',
          ownerId: 'A',
          queueRemote: true,
        );
        sync = LearningSync(db, remote, namespace: 'test', ownerId: 'A');
      }

      try {
        reopen();
        for (final text in ['one', 'two', 'three']) {
          await repository.saveNote(note(text));
        }
        await repository.deleteNote('n');
        final initial = await db.select(db.syncOutbox).get();
        await db.close();
        reopen();
        remote.failAfterCommit = true;
        await expectLater(sync.run(), throwsA(isA<TimeoutException>()));
        final interrupted = await db.select(db.syncOutbox).get();
        expect(interrupted.map((row) => row.attempts), [1, 0, 0, 0]);
        expect(remote.requests, hasLength(1));
        await db.close();
        reopen();
        remote.failAfterCommit = false;
        await sync.run();
        expect(remote.requests.first.params, remote.requests[1].params);
        expect(
          remote.requests.skip(1).map((op) => op.operationId),
          initial.map((op) => op.operationId),
        );
        expect(remote.requests.map((op) => op.base), [0, 0, 1, 2, 3]);
        expect(remote.requests.map((op) => op.payload['content']), [
          'one',
          'one',
          'two',
          'three',
          null,
        ]);
        expect(remote.receipts, hasLength(4));
        expect(remote.requests.last.delete, isTrue);
        expect(await db.select(db.syncOutbox).get(), isEmpty);
        await db.close();
        reopen();
        expect(
          (await db.select(db.localNotes).getSingle()).deletedAt,
          isNotNull,
        );
        await sync.run();
        expect(remote.requests, hasLength(5));
      } finally {
        await db.close();
        await dir.delete(recursive: true);
        db = AppDatabase(NativeDatabase.memory());
      }
    },
  );

  test(
    'ambiguous v3 blocks only its record and preserves its unsent successor',
    () async {
      await repository.saveNote(note('legacy'));
      final original = await db.select(db.syncOutbox).getSingle();
      final legacy = jsonDecode(original.payload) as Map;
      legacy.remove('_queue_version');
      await db.customStatement('UPDATE sync_outbox SET payload = ?', [
        jsonEncode(legacy),
      ]);
      await repository.saveNote(note('new'));
      await repository.setStatus('g', LearningStatus.mastered);
      final before = await db.select(db.syncOutbox).get();
      await expectLater(sync.run(), throwsStateError);
      expect(remote.requests.single.table, 'progress');
      expect(await db.select(db.syncOutbox).get(), before.take(2));
      expect((await repository.watchNotes('g').first).single.content, 'new');
    },
  );

  test(
    'corrupt JSON and reused IDs are retained without speculative sends',
    () async {
      await repository.saveNote(note('legacy'));
      await db.customStatement("UPDATE sync_outbox SET payload = '{'");
      await repository.setSaved('g', true);
      await repository.setStatus('g', LearningStatus.review);
      await db.customStatement(
        "UPDATE sync_outbox SET operation_id=(SELECT operation_id FROM sync_outbox WHERE entity_table='progress') WHERE entity_table='saved_grammar'",
      );
      final before = await db.select(db.syncOutbox).get();
      await expectLater(sync.run(), throwsStateError);
      expect(await db.select(db.syncOutbox).get(), before);
      expect(remote.requests, isEmpty);
    },
  );

  test(
    'snapshot conflict blocks followers but lets other records drain',
    () async {
      await repository.saveNote(note('one'));
      await sync.run();
      remote.rows['notes']!['n']!.addAll({'revision': 2, 'content': 'other'});
      await repository.saveNote(note('two'));
      await repository.saveNote(note('three'));
      await repository.setSaved('g', true);
      await sync.run();
      await sync.run();
      expect(remote.requests.map((op) => op.table), [
        'notes',
        'notes',
        'saved_grammar',
      ]);
      expect((await db.select(db.syncOutbox).get()).map((op) => op.attempts), [
        1,
        0,
      ]);
      expect(
        (await repository.watchNoteConflicts().first).single.localContent,
        'three',
      );
    },
  );

  test(
    'rebase only known profile fields then apply the next local change',
    () async {
      remote.rows['profiles'] = {
        'A': {
          'user_id': 'A',
          'display_name': 'Old',
          'goal': '',
          'jlpt_level': 'N5',
          'daily_minutes': 15,
          'updated_at': '2026-01-01T00:00:00Z',
          'revision': 2,
        },
      };
      await sync.run();
      await repository.saveProfile(const UserProfile(displayName: 'Changed'));
      await repository.saveProfile(
        const UserProfile(displayName: 'Changed', dailyMinutes: 25),
      );
      remote.rows['profiles']!['A']!.addAll({
        'revision': 3,
        'goal': 'Remote goal',
      });
      await sync.run();
      expect(remote.requests.map((op) => op.base), [2, 3, 4]);
      expect(
        remote.requests[1].operationId,
        isNot(remote.requests.first.operationId),
      );
      final profile = await repository.watchProfile().first;
      expect(profile.displayName, 'Changed');
      expect(profile.goal, 'Remote goal');
      expect(profile.dailyMinutes, 25);
    },
  );

  test(
    'retry after conflict uses one new ID and freezes it before a lost response',
    () async {
      remote.rows['saved_grammar'] = {
        'g': {
          'user_id': 'A',
          'grammar_id': 'g',
          'updated_at': '2026-01-01T00:00:00Z',
          'revision': 4,
        },
      };
      await repository.setSaved('g', false);
      remote.failAfterCommit = true;
      await expectLater(sync.run(), throwsA(isA<TimeoutException>()));
      final retry = await db.select(db.syncOutbox).getSingle();
      expect(retry.baseRevision, 4);
      expect(retry.operationId, isNot(remote.requests.first.operationId));
      remote.failAfterCommit = false;
      await sync.run();
      expect(remote.requests.last.params, remote.requests[1].params);
      expect(remote.receipts, hasLength(1));
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );

  test('migration v1 preserves legacy note and pending operation', () async {
    await db.close();
    db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE cached_grammar (namespace TEXT NOT NULL, grammar_id TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(namespace, grammar_id))',
          );
          sqlite.execute(
            'CREATE TABLE local_notes (namespace TEXT NOT NULL, owner_id TEXT NOT NULL, note_id TEXT NOT NULL, grammar_id TEXT NOT NULL, content TEXT NOT NULL, updated_at INTEGER NOT NULL, PRIMARY KEY(namespace, owner_id, note_id))',
          );
          sqlite.execute(
            'CREATE TABLE sync_outbox (sequence INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, namespace TEXT NOT NULL, owner_id TEXT NOT NULL, record_id TEXT NOT NULL, payload TEXT NOT NULL)',
          );
          sqlite.execute(
            "INSERT INTO local_notes VALUES ('test','A','n','g','legacy',1767225600)",
          );
          sqlite.execute(
            "INSERT INTO sync_outbox(namespace,owner_id,record_id,payload) VALUES ('test','A','n','{}')",
          );
          sqlite.execute('PRAGMA user_version = 1');
        },
      ),
    );
    final migrated = LocalLearningRepository(
      db,
      namespace: 'test',
      ownerId: 'A',
      queueRemote: true,
    );
    expect((await migrated.watchNotes('g').first).single.content, 'legacy');
    expect((await db.select(db.syncOutbox).get()).single.entityTable, 'notes');
    await migrated.setSaved('g', true);
    expect((await migrated.watchSummary().first).saved, {'g'});
    await expectLater(
      LearningSync(db, remote, namespace: 'test', ownerId: 'A').run(),
      throwsStateError,
    );
    expect(remote.requests.single.table, 'saved_grammar');
    expect((await db.select(db.syncOutbox).getSingle()).operationId, isEmpty);
  });

  test(
    'only RPC business fields are sent, including the initial profile',
    () async {
      remote.rows['profiles'] = {
        'A': {
          'user_id': 'A',
          'display_name': '',
          'goal': '',
          'jlpt_level': 'N5',
          'daily_minutes': 15,
          'updated_at': '2026-01-01T00:00:00Z',
        },
      };
      await repository.saveProfile(const UserProfile(displayName: 'Me'));
      await repository.setSaved('g', true);
      await repository.setStatus('g', LearningStatus.review);
      await repository.saveNote(note('edit'));
      await sync.run();
      final ops = remote.requests;
      expect(ops.first.base, 1);
      expect(ops.map((op) => op.payload), [
        {
          'display_name': 'Me',
          'goal': '',
          'jlpt_level': 'N5',
          'daily_minutes': 15,
        },
        {},
        {'status': 'review'},
        {'grammar_id': 'g', 'content': 'edit'},
      ]);
      expect(ops.last.params, {
        'p_operation_id': ops.last.operationId,
        'p_entity_table': 'notes',
        'p_record_id': 'n',
        'p_base_revision': 0,
        'p_delete': false,
        'p_payload': {'grammar_id': 'g', 'content': 'edit'},
      });
      expect(
        (await db.select(db.personalRecords).get()).map(
          (r) => r.serverRevision,
        ),
        unorderedEquals([2, 1, 1]),
      );
    },
  );

  test(
    'unknown profile base never overwrites a customized server profile',
    () async {
      remote.rows['profiles'] = {
        'A': {
          'user_id': 'A',
          'display_name': 'Other',
          'goal': '',
          'jlpt_level': 'N5',
          'daily_minutes': 15,
          'updated_at': '2026-01-01T00:00:00Z',
        },
      };
      await repository.saveProfile(const UserProfile(displayName: 'Me'));
      await expectLater(sync.run(), throwsStateError);
      expect(remote.requests, isEmpty);
      expect((await db.select(db.syncOutbox).getSingle()).baseRevision, 0);
      expect((await repository.watchProfile().first).displayName, 'Me');
    },
  );

  test(
    'missing snapshot RPC stops writes before reaching the legacy RPC',
    () async {
      await repository.saveNote(note('pending'));
      remote.failFetch = 'profiles';
      await expectLater(sync.run(), throwsStateError);
      expect(remote.requests, isEmpty);
      expect(await db.select(db.syncOutbox).get(), hasLength(1));
    },
  );

  for (final status in [
    'operation_mismatch',
    'legacy_receipt_unverified',
    'unknown',
    'applied',
  ]) {
    test(
      'unverified or incomplete response keeps the original request: $status',
      () async {
        await repository.saveNote(note('pending'));
        final before = await db.select(db.syncOutbox).getSingle();
        remote.rejection = status;
        await expectLater(sync.run(), throwsStateError);
        final after = await db.select(db.syncOutbox).getSingle();
        expect(after.operationId, before.operationId);
        expect(after.payload, before.payload);
        expect(after.conflictPayload, isNull);
        expect((await db.select(db.localNotes).getSingle()).serverRevision, 0);
      },
    );
  }

  test(
    'invalid owner, record, revision or content cannot acknowledge a write',
    () async {
      await repository.saveNote(note('local'));
      final op = PersonalMutation.fromOutbox(
        await db.select(db.syncOutbox).getSingle(),
      );
      final record = {
        'user_id': 'A',
        'id': 'n',
        'grammar_id': 'g',
        'content': 'local',
        'updated_at': '2026-01-01T00:00:00Z',
      };
      for (final invalid in [
        {
          'record': {...record, 'user_id': 'B'},
        },
        {
          'record': {...record, 'id': 'other'},
        },
        {
          'record': {...record, 'content': 'different'},
        },
        {'revision': 4},
      ]) {
        expect(
          () => PersonalReply.fromRpc(op, 'A', {
            'status': 'duplicate_ack',
            'revision': 1,
            'record': record,
            ...invalid,
          }),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'ack persists before pull failure and stale snapshots cannot downgrade it',
    () async {
      await repository.saveNote(note('one'));
      await sync.run();
      final old = Map.of(remote.rows['notes']!['n']!);
      await repository.saveNote(note('two'));
      remote.failFetch = 'notes';
      await expectLater(sync.run(), throwsStateError);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
      expect((await db.select(db.localNotes).getSingle()).serverRevision, 2);
      remote.failFetch = null;
      remote.rows['notes']!['n'] = old;
      await sync.run();
      final saved = await db.select(db.localNotes).getSingle();
      expect(saved.serverRevision, 2);
      expect(saved.content, 'two');
    },
  );

  test(
    'a failed ack transaction rolls back revision and retries the same ID',
    () async {
      await repository.saveNote(note('local'));
      await db.customStatement(
        "CREATE TRIGGER fail_ack BEFORE DELETE ON sync_outbox BEGIN SELECT RAISE(ABORT, 'fail'); END;",
      );
      await expectLater(sync.run(), throwsA(anything));
      expect((await db.select(db.localNotes).getSingle()).serverRevision, 0);
      expect(await db.select(db.syncOutbox).get(), hasLength(1));
      await db.customStatement('DROP TRIGGER fail_ack');
      await sync.run();
      expect(remote.requests.last.params, remote.requests.first.params);
      expect(remote.receipts, hasLength(1));
    },
  );

  test(
    'edit against a tombstone retains both the draft and deletion',
    () async {
      await repository.saveNote(note('original'));
      await sync.run();
      remote.rows['notes']!['n']!.addAll({
        'revision': 2,
        'deleted_at': '2026-02-03T00:00:00Z',
      });
      await repository.saveNote(note('draft'));
      await sync.run();
      final pending = await db.select(db.syncOutbox).getSingle();
      final conflict = jsonDecode(pending.conflictPayload!) as Map;
      expect(conflict['current_revision'], 2);
      expect(conflict['deleted_at'], isNotNull);
      final shown = (await repository.watchNoteConflicts().first).single;
      expect(shown.remoteDeleted, isTrue);
      expect(await db.select(db.syncOutbox).getSingle(), pending);
      await repository.resolveNoteConflict(
        'n',
        keepLocal: true,
        expected: shown,
      );
      final copy = (await repository.watchNotes('g').first).single;
      expect(copy.content, 'draft');
      expect(copy.id, isNot('n'));
      expect((await db.select(db.syncOutbox).getSingle()).baseRevision, 0);
      await sync.run();
      expect(remote.rows['notes']!['n']!['deleted_at'], isNotNull);
      expect(remote.rows['notes']![copy.id]!['content'], 'draft');
    },
  );

  test('stale local and remote choices do not remove later edits', () async {
    await repository.saveNote(note('first'));
    await sync.run();
    final server = remote.rows['notes']!['n']!;
    server.addAll({'revision': 2, 'content': 'other'});
    await repository.saveNote(note('local'));
    await sync.run();
    final shown = (await repository.watchNoteConflicts().first).single;
    await repository.saveNote(note('updated'));
    final pending = await db.select(db.syncOutbox).get();
    for (final keep in [true, false]) {
      await expectLater(
        repository.resolveNoteConflict('n', keepLocal: keep, expected: shown),
        throwsStateError,
      );
    }
    expect(await db.select(db.syncOutbox).get(), pending);
    server.addAll({'revision': 3, 'content': 'latest'});
    expect(await sync.verifyNoteChoice(shown), isFalse);
    final updated = (await repository.watchNoteConflicts().first).single;
    expect(updated.remoteContent, 'latest');
    expect(updated.localContent, 'updated');
    await repository.resolveNoteConflict(
      'n',
      keepLocal: true,
      expected: updated,
    );
    server.addAll({'revision': 4, 'content': 'another edit'});
    await sync.run();
    expect(
      (await repository.watchNoteConflicts().first).single.remoteRevision,
      4,
    );
    expect(server['content'], 'another edit');
  });

  test(
    'a local deletion needs an explicit decision against a newer server edit',
    () async {
      await repository.saveNote(note('first'));
      await sync.run();
      remote.rows['notes']!['n']!.addAll({'revision': 2, 'content': 'other'});
      await repository.deleteNote('n');
      await sync.run();
      final shown = (await repository.watchNoteConflicts().first).single;
      expect(shown.localDeleted, isTrue);
      await repository.resolveNoteConflict(
        'n',
        keepLocal: true,
        expected: shown,
      );
      await sync.run();
      expect(remote.requests.last.base, 2);
      expect(remote.requests.last.delete, isTrue);
      expect(await repository.watchNotes('g').first, isEmpty);
    },
  );

  test(
    'M3-05 multi-device note conflict is detected without data loss and resolves keepLocal or useRemote',
    () async {
      // 1. Initial note synced to server.
      await repository.saveNote(note('Bản gốc ban đầu'));
      await sync.run();
      expect(remote.rows['notes']!['n']!['content'], 'Bản gốc ban đầu');

      // 2. Another device modifies the note on the server while this device edits locally.
      remote.rows['notes']!['n'] = {
        'id': 'n',
        'user_id': 'A',
        'grammar_id': 'g',
        'content': 'Bản sửa từ thiết bị thứ 2 (Cloud)',
        'revision': 2,
        'updated_at': DateTime.utc(2026, 5, 2).toIso8601String(),
        'deleted_at': null,
      };
      await repository.saveNote(
        Note(
          id: 'n',
          grammarId: 'g',
          content: 'Bản sửa cục bộ trên máy này',
          updatedAt: DateTime.utc(2026, 5, 1),
        ),
      );

      // 3. Running sync detects divergence and records conflictPayload instead of overwriting.
      await sync.run();
      expect(
        (await repository.watchNotes('g').first).single.content,
        'Bản sửa cục bộ trên máy này',
      );
      expect(
        remote.rows['notes']!['n']!['content'],
        'Bản sửa từ thiết bị thứ 2 (Cloud)',
      );

      final conflicts = await repository.watchNoteConflicts().first;
      expect(conflicts, hasLength(1));
      expect(conflicts.single.noteId, 'n');
      expect(remote.requests.last.base, 1);
      final conflictedId = remote.requests.last.operationId;
      expect(conflicts.single.localContent, 'Bản sửa cục bộ trên máy này');
      expect(
        conflicts.single.remoteContent,
        'Bản sửa từ thiết bị thứ 2 (Cloud)',
      );

      // 4. Resolve by keeping local version -> clears conflict and syncs to remote.
      await repository.resolveNoteConflict(
        'n',
        keepLocal: true,
        expected: conflicts.single,
      );
      expect(await repository.watchNoteConflicts().first, isEmpty);
      await sync.run();
      expect(remote.requests.last.operationId, isNot(conflictedId));
      expect(remote.requests.last.base, 2);
      expect((await db.select(db.localNotes).getSingle()).serverRevision, 3);
      expect(
        remote.rows['notes']!['n']!['content'],
        'Bản sửa cục bộ trên máy này',
      );

      // 5. Simulate conflict and resolve by accepting remote version -> updates local note.
      final currentNote = (await repository.watchNotes('g').first).single;
      await repository.simulateNoteConflict(
        currentNote,
        remoteContent: 'Bản chuẩn từ máy chủ',
      );
      expect(await repository.watchNoteConflicts().first, hasLength(1));
      await repository.resolveNoteConflict(
        'n',
        keepLocal: false,
        expected: (await repository.watchNoteConflicts().first).single,
      );
      expect(await repository.watchNoteConflicts().first, isEmpty);
      expect(
        (await repository.watchNotes('g').first).single.content,
        'Bản chuẩn từ máy chủ',
      );
    },
  );
}
