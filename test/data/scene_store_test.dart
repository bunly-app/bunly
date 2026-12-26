import 'package:bunly/core/database/app_database.dart';
import 'package:bunly/features/learning/data/local_learning_repository.dart';
import 'package:bunly/features/practice/data/local_scene.dart';
import 'package:bunly/features/practice/domain/scene_session.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'completion preserves Home, private resume never enters outbox',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final home = LocalLearningRepository(
        db,
        namespace: 'demo',
        ownerId: 'A',
        queueRemote: true,
      );
      final store = LocalSceneStore(db, 'demo', 'A');
      final point = LessonCheckpoint('a' * 32, repaired: true, hintUsed: false);
      await store.save(point);
      expect(
        (await LocalSceneStore(db, 'demo', 'A').read())?.toJson(),
        point.toJson(),
      );
      expect(await LocalSceneStore(db, 'demo', 'B').read(), isNull);
      expect(await LocalSceneStore(db, 'connected', 'A').read(), isNull);
      final progressed = point.rememberFlash(help: true, retry: true);
      await store.save(progressed);
      final restored = await LocalSceneStore(db, 'demo', 'A').read();
      expect(restored?.toJson(), progressed.toJson());
      expect(await LocalSceneStore(db, 'demo', 'B').read(), isNull);
      expect(await LocalSceneStore(db, 'connected', 'A').read(), isNull);
      await store.save(null);
      expect(await store.read(), isNull);
      expect((await home.watchSummary().first).saved, isEmpty);
      // Legacy demo build wrote JSON null when Web acknowledged a run.
      await db
          .into(db.personalRecords)
          .insertOnConflictUpdate(
            PersonalRecordsCompanion.insert(
              namespace: 'demo',
              ownerId: 'A',
              entityTable: 'local_scene',
              recordId: 'museum',
              payload: 'null',
            ),
          );
      expect((await home.watchSummary().first).saved, isEmpty);
      expect(await store.read(), isNull);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );
}
