import 'dart:async';
import 'package:bunly/app/config.dart';
import 'package:bunly/app/providers.dart';
import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/auth/domain/auth_repository.dart';
import 'package:bunly/features/learning/domain/note.dart';
import 'package:bunly/features/practice/data/local_practice_storage_repository.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Signing out with profile open clears data and rejects late writes',
    () async {
      final sessions = StreamController<AppUser?>();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      addTearDown(sessions.close);
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          userProvider.overrideWith((_) => sessions.stream),
        ],
      );
      addTearDown(c.dispose);
      sessions.add(const AppUser('first', ''));
      await c.read(userProvider.future);
      c.listen(learningControllerProvider, (_, _) {}, fireImmediately: true);
      c.listen(noteControllerProvider, (_, _) {}, fireImmediately: true);
      final note = Note(
        id: 'test',
        grammarId: taiId,
        content: 'A',
        updatedAt: DateTime.utc(2026),
      );
      expect(await c.read(noteControllerProvider.notifier).save(note), isTrue);
      sessions.add(null);
      await c.pump();
      expect(c.read(userProvider).requireValue, isNull);
      expect(
        await c.read(learningRepositoryProvider).watchAllNotes().first,
        isEmpty,
      );
      expect(
        await c
            .read(learningControllerProvider.notifier)
            .perform((use) => use.setSaved(taiId, true)),
        isFalse,
      );
      expect(await c.read(noteControllerProvider.notifier).save(note), isFalse);
      sessions.add(const AppUser('second', ''));
      await c.pump();
      expect(
        await c.read(learningRepositoryProvider).watchAllNotes().first,
        isEmpty,
      );
      expect(await db.select(db.localNotes).get(), hasLength(1));
    },
  );
  test(
    'A signed-in user can save a sentence locally without starting a remote worker',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      const config = AppConfig(
        connected: true,
        supabaseUrl: 'https://example.invalid',
      );
      final c = ProviderContainer(
        overrides: [
          configProvider.overrideWithValue(config),
          databaseProvider.overrideWithValue(db),
          userProvider.overrideWith(
            (_) => Stream.value(const AppUser('mock', '')),
          ),
        ],
      );
      addTearDown(c.dispose);
      await c.read(userProvider.future);
      expect(c.read(learningSyncProvider), isNull);
      expect(c.read(practiceSyncProvider), isNull);
      expect(c.read(grammarAnalysisRepositoryProvider), isNull);
      expect(c.read(aiCoachRepositoryProvider), isNull);
      expect(c.read(sceneBridgeProvider), isNull);
      expect(
        (c.read(practiceStorageRepositoryProvider)
                as LocalPracticeStorageRepository)
            .queueRemote,
        isFalse,
      );
      await c
          .read(learningRepositoryProvider)
          .saveNote(
            Note(
              id: 'test',
              grammarId: taiId,
              content: '映画を見たいです',
              updatedAt: DateTime.utc(2026),
            ),
          );
      expect((await db.select(db.localNotes).getSingle()).content, '映画を見たいです');
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );
}
