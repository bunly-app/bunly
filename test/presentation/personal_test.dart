import 'dart:async';
import 'package:bunly/app/bunly_app.dart';
import 'package:bunly/app/bunly_theme.dart';
import 'package:bunly/app/config.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/auth/domain/auth_repository.dart';
import 'package:bunly/features/grammar/presentation/grammar_detail_screen.dart';
import 'package:bunly/features/learning/data/learning_sync.dart';
import 'package:bunly/features/learning/data/local_learning_repository.dart';
import 'package:bunly/features/learning/domain/note.dart';
import 'package:bunly/features/learning/domain/personal_repository.dart';
import 'package:bunly/features/learning/presentation/notebook_screen.dart';
import 'package:bunly/features/learning/presentation/sync_banner.dart';
import 'package:bunly/features/learning/presentation/profile_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import '../data/learning_sync_test.dart' show ControlledRemote;
import '../support/fake_practice_storage.dart';
import 'app_test.dart' show WidgetGrammar, WidgetLearning, SessionAuth;

class PersonalFake extends WidgetLearning {
  UserProfile profile = const UserProfile();
  LearningSummary summary = const LearningSummary({}, {});
  bool failStatus = false;
  final profileChanges = StreamController<UserProfile>.broadcast();
  final summaryChanges = StreamController<LearningSummary>.broadcast();
  @override
  Stream<UserProfile> watchProfile() async* {
    yield profile;
    yield* profileChanges.stream;
  }

  @override
  Stream<LearningSummary> watchSummary() async* {
    yield summary;
    yield* summaryChanges.stream;
  }

  @override
  Future<void> saveProfile(UserProfile p) async {
    profile = p;
    profileChanges.add(p);
  }

  @override
  Future<void> setSaved(String id, bool saved) async {
    final ids = Set<String>.of(summary.saved);
    saved ? ids.add(id) : ids.remove(id);
    summary = LearningSummary(ids, summary.statuses);
    summaryChanges.add(summary);
  }

  @override
  Future<void> setStatus(String id, LearningStatus status) async {
    if (failStatus) throw StateError('storage unavailable');
    summary = LearningSummary(summary.saved, {...summary.statuses, id: status});
    summaryChanges.add(summary);
  }
}

class _DelayedLearning extends LocalLearningRepository {
  _DelayedLearning(super.database, String owner)
    : super(namespace: _config.namespace, ownerId: owner, queueRemote: true);

  final choices = <(String, bool)>[];
  Completer<void>? gate;

  @override
  Future<void> resolveNoteConflict(
    String noteId, {
    required bool keepLocal,
    required NoteConflict expected,
  }) async {
    choices.add((noteId, keepLocal));
    if (gate != null) await gate!.future;
    await super.resolveNoteConflict(
      noteId,
      keepLocal: keepLocal,
      expected: expected,
    );
  }
}

const _config = AppConfig(connected: true);

void main() {
  for (final editing in [false, true]) {
    testWidgets(
      'retry reads only the open grammar and preserves the draft, editing=$editing',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(440, 2400);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final repo = PersonalFake();
        final practice = FakePracticeStorageRepository();
        final notes = StreamController<List<Note>>.broadcast();
        final grammar = WidgetGrammar();
        final point = (await grammar.load()).points.first;
        final saved = Note(
          id: 'existing',
          grammarId: point.id,
          content: 'original',
          updatedAt: DateTime.utc(2026),
        );
        if (editing) repo.notes.add(saved);
        final reads = <String>[];
        addTearDown(notes.close);
        addTearDown(practice.dispose);
        addTearDown(repo.changes.close);
        addTearDown(repo.summaryChanges.close);
        addTearDown(repo.profileChanges.close);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              learningRepositoryProvider.overrideWithValue(repo),
              grammarRepositoryProvider.overrideWithValue(grammar),
              practiceStorageRepositoryProvider.overrideWithValue(practice),
              notesProvider.overrideWith((ref, id) {
                reads.add(id);
                return reads.length == 1 ? notes.stream : repo.watchNotes(id);
              }),
            ],
            child: MaterialApp(
              theme: bunlyTheme(Brightness.light),
              home: GrammarDetailScreen(point: point),
            ),
          ),
        );
        notes.add(List.of(repo.notes));
        await tester.pumpAndSettle();
        if (editing) {
          await tester.tap(find.byTooltip('Sửa ghi chú'));
          await tester.pumpAndSettle();
        }
        final field = find.byType(TextField);
        await tester.enterText(field, 'bản nháp');
        notes.addError(StateError('read failed'));
        await tester.pumpAndSettle();
        expect(find.text('Chưa tải được danh sách ghi chú.'), findsOneWidget);
        expect(find.textContaining('Chưa lưu được ghi chú'), findsNothing);
        await tester.tap(find.text('Thử tải lại'));
        await tester.pumpAndSettle();
        expect(reads, [point.id, point.id]);
        expect(find.text('Thử tải lại'), findsNothing);
        expect(tester.widget<TextField>(field).controller!.text, 'bản nháp');
        expect(repo.notes, editing ? [saved] : isEmpty);
        await tester.tap(find.text(editing ? 'Lưu chỉnh sửa' : 'Lưu ghi chú'));
        await tester.pumpAndSettle();
        expect(repo.notes.single.content, 'bản nháp');
        if (editing) expect(repo.notes.single.id, saved.id);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  group('Notebook conflict', () {
    late AppDatabase db;
    late _DelayedLearning repo;
    late ControlledRemote remote;
    late LearningSync sync;
    late StreamController<AppUser> users;
    final local = find.byKey(const ValueKey('conflict-keep-local-n'));
    final server = find.byKey(const ValueKey('conflict-use-remote-n'));
    final failure = find.text('Chưa lưu được lựa chọn. Hãy thử lại.');

    void conflictTest(String name, WidgetTesterCallback body) {
      testWidgets(name, (tester) async {
        db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        repo = _DelayedLearning(db, 'A');
        remote = ControlledRemote();
        sync = LearningSync(
          db,
          remote,
          namespace: repo.namespace,
          ownerId: 'A',
        );
        users = StreamController<AppUser>.broadcast();
        addTearDown(users.close);
        try {
          await body(tester);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
          sync.stop();
        }
      });
    }

    Future<void> seedConflict(LearningSync worker, String id) async {
      final owner = worker.ownerId;
      final label = owner == 'A' ? id : '$owner $id';
      final repository = owner == 'A' ? repo : _DelayedLearning(db, owner);
      await repository.saveNote(
        Note(
          id: id,
          grammarId: 'g',
          content: 'local $label',
          updatedAt: DateTime.utc(2026),
        ),
      );
      final remote = worker.remote as ControlledRemote;
      remote.rows.putIfAbsent('notes', () => {})[id] = {
        'id': id,
        'user_id': owner,
        'grammar_id': 'g',
        'content': 'remote $label',
        'updated_at': DateTime.utc(2026, 2).toIso8601String(),
      };
      await worker.run();
    }

    Future<void> showNotebook(
      WidgetTester tester, {
      bool banner = false,
      bool two = false,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(450, 2200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = SessionAuth();
      addTearDown(auth.controller.close);
      addTearDown(auth.recoveryController.close);
      if (two) await seedConflict(sync, 'm');
      await seedConflict(sync, 'n');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            configProvider.overrideWithValue(_config),
            authRepositoryProvider.overrideWithValue(auth),
            databaseProvider.overrideWithValue(db),
            userProvider.overrideWith((ref) async* {
              yield const AppUser('A', 'a@example.test');
              yield* users.stream;
            }),
            learningRepositoryProvider.overrideWith(
              (ref) => ref.watch(userProvider).valueOrNull?.id == 'B'
                  ? _DelayedLearning(db, 'B')
                  : repo,
            ),
            grammarRepositoryProvider.overrideWithValue(WidgetGrammar()),
            learningSyncProvider.overrideWithValue(sync),
            practiceSyncProvider.overrideWithValue(null),
          ],
          child: MaterialApp(
            theme: bunlyTheme(Brightness.light),
            home: Scaffold(
              body: Column(
                children: [
                  if (banner) const SyncBanner(),
                  Expanded(child: NotebookScreen(onBrowse: () {})),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(local, findsOneWidget);
    }

    conflictTest(
      'locks both actions per note across rapid taps and tab changes',
      (tester) async {
        await showNotebook(tester, two: true);
        final gate = repo.gate = Completer<void>();
        await tester.tap(local);
        await tester.tap(local);
        await tester.tap(server);
        await tester.pumpAndSettle();
        expect(repo.choices, [('n', true)]);
        expect(tester.widget<OutlinedButton>(local).onPressed, isNull);
        expect(tester.widget<OutlinedButton>(server).onPressed, isNull);
        expect(
          find.bySemanticsLabel(RegExp('Đang lưu lựa chọn')),
          findsOneWidget,
        );
        final other = find.byKey(const ValueKey('conflict-use-remote-m'));
        expect(tester.widget<OutlinedButton>(other).onPressed, isNotNull);
        await tester.tap(find.text('Ghi chú (2)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mẫu đã lưu (0)'));
        await tester.pumpAndSettle();
        expect(tester.widget<OutlinedButton>(server).onPressed, isNull);
        expect(repo.choices, [('n', true)]);
        gate.complete();
        await tester.pumpAndSettle();
        expect(local, findsNothing);
        expect(other, findsOneWidget);
        expect(remote.rows['notes']!['n']!['content'], 'local n');
      },
    );

    conflictTest(
      'zero pending still shows conflicts on notebook, banner and profile',
      (tester) async {
        await showNotebook(tester, banner: true);
        expect(find.text('Cần xử lý xung đột (1)'), findsOneWidget);
        expect(find.text('Không có mục chờ'), findsNothing);
        expect(
          find.textContaining('1 xung đột ghi chú'),
          findsAtLeastNWidgets(2),
        );
        final navigator = Navigator.of(
          tester.element(find.byType(NotebookScreen)),
        );
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Cần xử lý xung đột'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Không có mục chờ'), findsNothing);
        expect(
          find.text('Có 1 xung đột ghi chú trong Sổ học.'),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Cần xử lý xung đột (1)'), findsOneWidget);
      },
    );

    conflictTest('new server deletion requires review and a new note ID', (
      tester,
    ) async {
      await showNotebook(tester);
      remote.rows['notes']!['n']!.addAll({
        'revision': 2,
        'deleted_at': '2026-06-01T00:00:00Z',
      });
      await tester.tap(server);
      await tester.pumpAndSettle();
      expect(repo.choices, isEmpty);
      expect(find.text('Lưu thành ghi chú mới'), findsOneWidget);
      expect(find.text('Chấp nhận xóa'), findsOneWidget);
      await tester.tap(local);
      await tester.pumpAndSettle();
      expect(remote.rows['notes'], hasLength(2));
      expect(remote.rows['notes']!['n']!['deleted_at'], isNotNull);
      final saved = remote.rows['notes']!.values.singleWhere(
        (row) => row['id'] != 'n',
      );
      expect(saved['content'], 'local n');
    });

    conflictTest(
      'local failure preserves both versions and permits one manual retry',
      (tester) async {
        await showNotebook(tester);
        final before = await db.select(db.syncOutbox).get();
        final gate = repo.gate = Completer<void>();
        await tester.tap(server);
        await tester.tap(local);
        gate.completeError(StateError('write failed'));
        await tester.pumpAndSettle();
        expect(failure, findsOneWidget);
        expect(find.text('local n'), findsOneWidget);
        expect(find.text('remote n'), findsOneWidget);
        expect(await db.select(db.syncOutbox).get(), equals(before));
        expect(repo.choices, [('n', false)]);
        expect(tester.widget<OutlinedButton>(local).onPressed, isNotNull);
        repo.gate = null;
        await tester.tap(server);
        await tester.pumpAndSettle();
        expect(repo.choices, [('n', false), ('n', false)]);
        expect(failure, findsNothing);
        expect(server, findsNothing);
        expect(
          (await db.select(db.localNotes).getSingle()).content,
          'remote n',
        );
        expect(await db.select(db.syncOutbox).get(), isEmpty);
        expect(remote.calls, 0);
      },
    );

    conflictTest(
      'sync retry sends the pending choice without resolving again',
      (tester) async {
        await showNotebook(tester, banner: true);
        remote.offline = true;
        await tester.tap(local);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        final pending = (await db.select(db.syncOutbox).get()).single;
        expect(pending.conflictPayload, isNull);
        expect(pending.operationId, isNotEmpty);
        expect((await db.select(db.localNotes).getSingle()).content, 'local n');
        expect(failure, findsNothing);
        expect(local, findsNothing);
        final retry = find.text('Chưa đồng bộ được. Chạm để thử lại.');
        expect(retry, findsOneWidget);
        remote.offline = false;
        remote.duringUpsert = () async {
          expect(
            (await db.select(db.syncOutbox).get()).single,
            pending.copyWith(attempts: pending.attempts + 1),
          );
        };
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(repo.choices, [('n', true)]);
        expect(remote.calls, 1);
        expect(remote.rows['notes']!['n']!['content'], 'local n');
        expect(await db.select(db.syncOutbox).get(), isEmpty);
        expect(retry, findsNothing);
      },
    );

    conflictTest(
      'new content replaces stale feedback and requires a fresh choice',
      (tester) async {
        await showNotebook(tester);
        final gate = repo.gate = Completer<void>();
        await tester.tap(server);
        await repo.saveNote(
          Note(
            id: 'n',
            grammarId: 'g',
            content: 'updated',
            updatedAt: DateTime.utc(2026, 3),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<OutlinedButton>(local).onPressed, isNull);
        gate.completeError(StateError('old choice'));
        await tester.pumpAndSettle();
        expect(find.text('updated'), findsOneWidget);
        expect(find.textContaining('Hãy xem lại'), findsOneWidget);
        expect(failure, findsNothing);
        expect(repo.choices, [('n', false)]);
        expect(tester.widget<OutlinedButton>(local).onPressed, isNotNull);
      },
    );

    conflictTest(
      'account switch isolates the same note ID from a late failure',
      (tester) async {
        final other = LearningSync(
          db,
          ControlledRemote()..user = 'B',
          namespace: repo.namespace,
          ownerId: 'B',
        );
        await seedConflict(other, 'n');
        other.stop();
        await showNotebook(tester);
        final gate = repo.gate = Completer<void>();
        await tester.tap(local);
        users.add(const AppUser('B', 'b@example.test'));
        await tester.pumpAndSettle();
        gate.completeError(StateError('previous owner'));
        await tester.pumpAndSettle();
        expect(find.text('local n'), findsNothing);
        expect(find.text('remote n'), findsNothing);
        expect(find.text('local B n'), findsOneWidget);
        expect(find.text('remote B n'), findsOneWidget);
        expect(tester.widget<OutlinedButton>(local).onPressed, isNotNull);
        expect(find.textContaining('Hãy xem lại'), findsNothing);
        expect(failure, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    conflictTest(
      'closing during a save leaves the operation queued without a disposed ref',
      (tester) async {
        await showNotebook(tester);
        final gate = repo.gate = Completer<void>();
        await tester.tap(local);
        await tester.pumpWidget(const SizedBox());
        gate.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          (await db.select(db.syncOutbox).get()).single.conflictPayload,
          isNull,
        );
      },
    );
  });

  testWidgets('profile validates and saved/status UI uses domain commands', (
    tester,
  ) async {
    final repository = PersonalFake();
    final practiceStorage = FakePracticeStorageRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          learningRepositoryProvider.overrideWithValue(repository),
          grammarRepositoryProvider.overrideWithValue(WidgetGrammar()),
          practiceStorageRepositoryProvider.overrideWithValue(practiceStorage),
        ],
        child: const BunlyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hồ sơ học tập'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), ' Hoàng ');
    await tester.enterText(find.byType(TextField).at(2), '0');
    await tester.tap(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hồ sơ không hợp lệ'), findsOneWidget);
    expect(repository.profile.displayName, isEmpty);
    await tester.enterText(find.byType(TextField).at(2), '30');
    await tester.tap(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    expect(repository.profile.displayName, 'Hoàng');
    expect(repository.profile.dailyMinutes, 30);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tra cứu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('N4 · 〜たことがある'));
    await tester.pumpAndSettle();
    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Lưu mẫu'),
      250,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu mẫu'));
    await tester.pumpAndSettle();
    expect(repository.summary.saved, {'g'});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('status-pill-mastered')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('status-pill-mastered')));
    await tester.pumpAndSettle();
    expect(repository.summary.statusOf('g'), LearningStatus.mastered);
    await tester.ensureVisible(find.text('Bỏ lưu mẫu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ lưu mẫu'));
    await tester.pumpAndSettle();
    expect(repository.summary.saved, isEmpty);
    repository.failStatus = true;
    await tester.ensureVisible(
      find.byKey(const ValueKey('status-pill-review')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('status-pill-review')));
    await tester.pumpAndSettle();
    expect(repository.summary.statusOf('g'), LearningStatus.mastered);
    expect(find.text('Chưa lưu được thay đổi. Hãy thử lại.'), findsOneWidget);
    final selectedMasteredPill = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byKey(const ValueKey('status-pill-mastered')),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected == true,
            ),
          )
          .first,
    );
    expect(selectedMasteredPill.properties.selected, isTrue);
    await tester.pumpWidget(const SizedBox());
    await repository.changes.close();
    await repository.profileChanges.close();
    await repository.summaryChanges.close();
    await practiceStorage.dispose();
  });
}
